import { createHash, randomUUID } from 'node:crypto';
import { mkdir, open, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { check, decodeTextures, optimizeTextures, readGlb, summarizeGlb, validateGlb } from './glb.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const registryPath = resolve(root, 'public/assets/registry.json');
const ledgerPath = resolve(root, 'assets/generation-ledger.json');
const plan = await readJson(resolve(root, 'assets/generation-plan.json'));
const providers = ['meshy', 'tripo'];

async function readJson(path) {
  return JSON.parse(await readFile(path, 'utf8'));
}

async function atomicallyWrite(path, data) {
  const temporary = `${path}.${randomUUID()}.tmp`;
  try {
    await writeFile(temporary, data, { flag: 'wx' });
    await rename(temporary, path);
  } finally {
    await rm(temporary, { force: true });
  }
}

function writeJson(path, value) {
  return atomicallyWrite(path, `${JSON.stringify(value, null, 2)}\n`);
}

async function lock(path, work) {
  const file = `${path}.lock`;
  const handle = await open(file, 'wx').catch((error) => {
    if (error.code !== 'EEXIST') throw error;
    throw new Error(`Another process holds ${file}.`);
  });
  try {
    return await work();
  } finally {
    await handle.close();
    await rm(file);
  }
}

function print(data) {
  console.log(JSON.stringify(data, null, 2));
}

function specFor(id) {
  check(Object.hasOwn(plan.assets, id), `Unknown asset: ${id ?? '(none)'}.`);
  return plan.assets[id];
}

function sha256(bytes) {
  return createHash('sha256').update(bytes).digest('hex');
}

function numberOrNull(value) {
  return value === null || (Number.isFinite(value) && value >= 0);
}

function isText(value) {
  return typeof value === 'string' && value.trim().length > 0;
}

function validTask(task) {
  return providers.includes(task?.provider) && Object.hasOwn(plan.assets, task?.asset) &&
    plan.assets[task.asset].provider === task.provider && isText(task.stage) && isText(task.taskId) &&
    ['submitted', 'succeeded', 'failed', 'cancelled'].includes(task.status) &&
    numberOrNull(task.estimatedCredits) && numberOrNull(task.billedCredits);
}

function validProvenance(provenance, entry, ledger, spec) {
  check(provenance?.provider === spec.provider, 'Asset provenance does not identify the expected provider.');
  const license = provenance.license;
  let terms;
  try {
    terms = new URL(license?.termsUrl);
  } catch {
    throw new Error('License requires a valid terms URL.');
  }
  check(isText(license?.name) && terms.protocol === 'https:' && /^\d{4}-\d\d-\d\d$/.test(license.reviewedOn) &&
    license.publicationAllowed === true, 'Record the governing license, review date and permission to publish the GLB.');
  check(Array.isArray(provenance.taskIds) && provenance.taskIds.length > 0 &&
    new Set(provenance.taskIds).size === provenance.taskIds.length &&
    provenance.taskIds.every((id) => ledger.tasks.some((task) => task.taskId === id &&
      task.asset === entry.id && task.provider === spec.provider && task.status === 'succeeded')),
  'Asset provenance needs successful provider task IDs from the generation ledger.');
}

function providerPlan(id, lite = false) {
  const spec = specFor(id);
  const prompt = `${spec.prompt} ${plan.sharedStyle}`;
  if (spec.provider === 'meshy' && lite) {
    return {
      id, provider: spec.provider, prompt,
      model: 'meshy-6-lite',
      referenceFile: `assets/references/${id}.png`,
      hostedInput: { ai_model: 'meshy-6-lite', should_texture: false },
      stages: [
        { name: 'untextured geometry', estimatedCredits: 5 },
        { name: 'local geometry cleanup, textures, and any required skinning and animation', estimatedCredits: 0 },
      ],
      estimateSource: 'Connected Meshy balance quote',
      assumptions: 'Prepare reference art first. Confirm the untextured GLB download and remaining monthly allowance before submitting the batch.',
    };
  }
  if (spec.provider === 'meshy') {
    const humanoid = spec.skeleton === 'humanoid' && id !== 'rider-uniform';
    const model = humanoid || id === 'rider-uniform' ? 'meshy-t2.5' : 'meshy-t2';
    const generationArgs = [
      'image-to-3d', 'create', '--image-url', 'REFERENCE.png', '--model-type', 'smart-topology', '--ai-model', model,
      '--target-polycount', String(Math.min(spec.maxTriangles, 12000)), '--texture-model', 'meshy-n1',
      '--target-formats', 'glb', '--async', '--format', 'json', '--no-update-check',
    ];
    if (spec.skeleton === 'humanoid') generationArgs.push('--pose-mode', 't-pose');
    return {
      id, provider: spec.provider, prompt,
      model: `${model} + meshy-n1`,
      generationCommand: ['meshy', ...generationArgs],
      stages: [
        { name: 'smart topology geometry and 2K texture', estimatedCredits: 15 },
        ...(humanoid ? [
          { name: 'rig check', estimatedCredits: 1 },
          { name: 'rig with walk and run', estimatedCredits: 5 },
          { name: 'idle', estimatedCredits: 3 },
          { name: 'combat', estimatedCredits: 3 },
        ] : []),
      ],
      estimateSource: 'https://docs.meshy.ai/en/api/pricing',
      assumptions: 'Uses reference art prepared outside Meshy. Confirm the provider quote, plan eligibility, and available downloads.',
    };
  }
  const args = [
    'make', prompt, '--model', 'tripo-v3.1', '--then', 'rig-check', '-p', 'face_limit=24000',
    '-p', 'texture_quality=detailed', '-o', 'scratch', '--json',
  ];
  return {
    id, provider: spec.provider, prompt,
    model: 'tripo-v3.1',
    wireModel: 'v3.1-20260211',
    generationCommand: ['tripo', ...args],
    dryRunCommand: ['tripo', ...args, '--dry-run'],
    stages: [
      { name: 'text to 3D with detailed texture', estimatedCredits: 30 },
      { name: 'rig check', estimatedCredits: 0 },
    ],
    conditionalStages: [{ name: 'rig', estimatedCredits: 25 }, { name: 'supported retargets', estimatedCreditsPerClip: 10 }],
    assumptions: 'Use the rig check to judge eligibility. A positive result still requires inspection of separate leg and wing chains.',
  };
}

function validateMetadata(entry, spec, bytes, ledger, decodeImages) {
  check(Number.isFinite(entry.scale) && entry.scale > 0, 'Model scale must be positive.');
  if (entry.heightMeters !== undefined) {
    check(Number.isFinite(entry.heightMeters) && entry.heightMeters > 0, 'Target height must be positive.');
  }
  if (entry.yawOffsetDegrees !== undefined) check(Number.isFinite(entry.yawOffsetDegrees), 'Yaw must be finite.');
  const glb = readGlb(bytes);
  validProvenance(entry.provenance, entry, ledger, spec);
  const report = validateGlb(bytes, glb, entry, spec, plan.humanoidBones);
  if (decodeImages) decodeTextures(glb);
  if (spec.requiredModules) {
    const summary = summarizeGlb(glb);
    for (const module of spec.requiredModules) {
      const name = entry.modules?.[module];
      const matches = glb.document.nodes.filter((node) => node.name === name && node.mesh !== undefined);
      check(isText(name) && summary.nodes.includes(name) && matches.length === 1,
        `Module ${module} needs one uniquely named active mesh node.`);
    }
    check(new Set(spec.requiredModules.map((module) => entry.modules[module])).size === spec.requiredModules.length,
      'Courtyard modules must map to distinct mesh nodes.');
  }
  return report;
}

async function validateAll(requireReady, decodeImages) {
  const registry = await readJson(registryPath);
  const ledger = await readJson(ledgerPath);
  check(registry.version === 1 && Array.isArray(registry.assets), 'Invalid registry.');
  check(ledger.version === 1 && ledger.tasks.every(validTask), 'Invalid generation ledger.');
  const ids = registry.assets.map(({ id }) => id);
  check(ids.length === Object.keys(plan.assets).length && new Set(ids).size === ids.length, 'Registry IDs do not match the generation plan.');
  let ready = 0;
  for (const entry of registry.assets) {
    const spec = specFor(entry.id);
    if (entry.status === 'pending') {
      console.log(`PENDING  ${entry.id}`);
      continue;
    }
    check(entry.status === 'ready', `Unrecognized status on ${entry.id}.`);
    check(/^[a-f0-9]{64}$/.test(entry.sha256) && entry.file === `assets/models/${entry.id}-${entry.sha256.slice(0, 12)}.glb`,
      `Invalid local model path or checksum for ${entry.id}.`);
    const bytes = await readFile(resolve(root, 'public', entry.file));
    check(entry.sha256 === sha256(bytes), `Checksum mismatch for ${entry.id}.`);
    const report = validateMetadata(entry, spec, bytes, ledger, decodeImages);
    ready++;
    console.log(`PASS     ${entry.id} (${report.triangles} triangles, ${report.images} images, ${report.clips} required clips)`);
  }
  const pending = registry.assets.length - ready;
  console.log(`${ready} ready assets validated, ${pending} pending.`);
  check(!requireReady || pending === 0, 'Required assets are still pending.');
}

async function importAsset(id, modelPath, metadataPath, optimize) {
  const spec = specFor(id);
  check(modelPath && metadataPath, 'Usage: assets:import -- <asset-id> <source.glb> <metadata.json> [--optimize]');
  const source = await readFile(modelPath);
  const bytes = optimize ? optimizeTextures(source, spec.maxTextureEdge) : source;
  const metadata = await readJson(metadataPath);
  check(metadata && typeof metadata === 'object' && !Array.isArray(metadata), 'Expected an asset metadata object.');
  const ledger = await readJson(ledgerPath);

  await lock(registryPath, async () => {
    const registry = await readJson(registryPath);
    const original = registry.assets.find((asset) => asset.id === id);
    check(original, `Missing registry entry for ${id}.`);
    const checksum = sha256(bytes);
    const file = `assets/models/${id}-${checksum.slice(0, 12)}.glb`;
    const allowed = ['animations', 'bones', 'heightMeters', 'scale', 'yawOffsetDegrees', 'modules'];
    const overrides = Object.fromEntries(allowed.filter((field) => Object.hasOwn(metadata, field)).map((field) => [field, metadata[field]]));
    const license = Object.fromEntries(['name', 'termsUrl', 'reviewedOn', 'publicationAllowed'].map((field) => [field, metadata.license?.[field]]));
    const entry = {
      ...original, ...overrides, id, file, status: 'ready', sha256: checksum,
      provenance: { provider: spec.provider, taskIds: metadata.taskIds, license },
    };
    const report = validateMetadata(entry, spec, bytes, ledger, optimize);
    const destination = resolve(root, 'public', file);
    await mkdir(dirname(destination), { recursive: true });
    await atomicallyWrite(destination, bytes);
    registry.assets = registry.assets.map((asset) => asset.id === id ? { ...entry, model: report } : asset);
    await writeJson(registryPath, registry);
    print({ id, file, sourceBytes: source.length, ...report });
  });
}

async function recordTask(receiptPath) {
  check(receiptPath, 'Usage: assets:record -- <task-record.json>');
  const receipt = await readJson(receiptPath);
  const task = Object.fromEntries(
    ['asset', 'provider', 'taskId', 'stage', 'status', 'estimatedCredits', 'billedCredits'].map((key) => [key, receipt[key]]),
  );
  check(validTask(task), 'Invalid task record. See docs/asset-pipeline.md.');
  await lock(ledgerPath, async () => {
    const ledger = await readJson(ledgerPath);
    const original = ledger.tasks.find((record) => record.provider === task.provider && record.taskId === task.taskId);
    check(!original || (original.asset === task.asset && original.stage === task.stage),
      'A provider task ID already belongs to a different asset or stage.');
    ledger.tasks = ledger.tasks.filter((record) => record !== original);
    ledger.tasks.push({ ...task, recordedAt: new Date().toISOString() });
    await writeJson(ledgerPath, ledger);
  });
  print(task);
}

async function reportCost() {
  const { tasks } = await readJson(ledgerPath);
  print(providers.map((provider) => {
    const records = tasks.filter((task) => task.provider === provider);
    return {
      provider,
      estimateCredits: records.reduce((sum, task) => sum + (task.estimatedCredits ?? 0), 0),
      knownBilledCredits: records.reduce((sum, task) => sum + (task.billedCredits ?? 0), 0),
      unknownBilledTasks: records.filter((task) => task.billedCredits === null).length,
      trackedTasks: records.length,
    };
  }));
}

const [command, ...args] = process.argv.slice(2);
try {
  switch (command) {
    case 'plan': {
      const ids = args.filter((arg) => arg !== '--lite');
      check(ids.length <= 1, 'Usage: assets:plan -- [asset-id] [--lite]');
      const lite = args.includes('--lite');
      print(ids.length ? providerPlan(ids[0], lite) : Object.keys(plan.assets).map((id) => providerPlan(id, lite)));
      break;
    }
    case 'inspect': {
      check(args[0], 'Usage: assets:inspect -- <source.glb>');
      const bytes = await readFile(args[0]);
      print({ bytes: bytes.length, ...summarizeGlb(readGlb(bytes)) });
      break;
    }
    case 'import':
      check(args.length === 3 || (args.length === 4 && args[3] === '--optimize'),
        'Usage: assets:import -- <asset-id> <source.glb> <metadata.json> [--optimize]');
      await importAsset(args[0], args[1], args[2], args[3] === '--optimize');
      break;
    case 'validate':
      await validateAll(args.includes('--require-ready'), args.includes('--decode-textures'));
      break;
    case 'record':
      await recordTask(args[0]);
      break;
    case 'cost':
      await reportCost();
      break;
    default:
      throw new Error('Commands: plan, inspect, import, validate, record, cost.');
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
