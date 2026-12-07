import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const JSON_CHUNK = 0x4e4f534a;
const BIN_CHUNK = 0x004e4942;
const align = (length) => Math.ceil(length / 4) * 4;
const componentBytes = { 5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4 };
const components = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT2: 4, MAT3: 9, MAT4: 16 };

export function check(condition, message) {
  if (!condition) throw new Error(message);
}

export function readGlb(bytes) {
  check(bytes.length >= 20 && bytes.toString('ascii', 0, 4) === 'glTF', 'Expected a binary GLB.');
  check(bytes.readUInt32LE(4) === 2 && bytes.readUInt32LE(8) === bytes.length, 'Invalid GLB version or file length.');
  let document;
  let binary;
  for (let offset = 12; offset < bytes.length;) {
    check(offset + 8 <= bytes.length, 'Truncated GLB chunk header.');
    const length = bytes.readUInt32LE(offset);
    const type = bytes.readUInt32LE(offset + 4);
    check(length % 4 === 0 && offset + 8 + length <= bytes.length, 'Invalid GLB chunk length.');
    const data = bytes.subarray(offset + 8, offset + 8 + length);
    if (type === JSON_CHUNK) {
      check(offset === 12, 'The GLB JSON chunk must appear first and only once.');
      document = JSON.parse(data.toString('utf8'));
    } else {
      check(type === BIN_CHUNK && binary === undefined, 'Expected a single embedded BIN chunk.');
      binary = data;
    }
    offset += 8 + length;
  }
  check(document?.asset?.version === '2.0' && binary, 'Expected glTF 2.0 with embedded data.');
  check(document.buffers?.length === 1 && document.buffers[0].uri === undefined, 'External buffers are unsupported.');
  const dataLength = document.buffers[0].byteLength;
  check(Number.isInteger(dataLength) && dataLength > 0 && binary.length - dataLength >= 0 && binary.length - dataLength <= 3,
    'Embedded buffer length does not match BIN data.');
  for (const extension of ['KHR_draco_mesh_compression', 'EXT_meshopt_compression', 'KHR_texture_basisu', 'EXT_texture_webp']) {
    check(!document.extensionsUsed?.includes(extension), `Export without ${extension} for the Phase 1 asset format.`);
  }

  const views = (document.bufferViews ?? []).map((view, index) => {
    const start = view.byteOffset ?? 0;
    const end = start + view.byteLength;
    check(view.buffer === 0 && Number.isInteger(start) && start >= 0 && Number.isInteger(view.byteLength) &&
      view.byteLength > 0 && end <= dataLength, `Invalid buffer view ${index}.`);
    return binary.subarray(start, end);
  });
  return { document, views };
}

function getAccessor(glb, index) {
  const accessor = glb.document.accessors?.[index];
  check(accessor && Number.isInteger(accessor.count) && accessor.count > 0, `Missing or empty accessor ${index}.`);
  return accessor;
}

function getter(glb, index) {
  const accessor = getAccessor(glb, index);
  const view = glb.views[accessor.bufferView];
  const width = componentBytes[accessor.componentType];
  const count = components[accessor.type];
  const size = width * count;
  const offset = accessor.byteOffset ?? 0;
  const stride = glb.document.bufferViews[accessor.bufferView]?.byteStride ?? size;
  check(view && !accessor.sparse && size > 0 && stride >= size && Number.isInteger(offset) && offset >= 0 &&
    offset + stride * (accessor.count - 1) + size <= view.length, `Invalid or sparse accessor ${index}.`);
  return { ...accessor, countComponents: count, floatAt: (key, component) => view.readFloatLE(offset + key * stride + component * width) };
}

function imageDimensions(glb, image, index) {
  const data = glb.views[image.bufferView];
  check(image.uri === undefined && data && ['image/png', 'image/jpeg'].includes(image.mimeType),
    `Image ${index} must be embedded PNG or JPEG.`);
  if (image.mimeType === 'image/png') {
    check(data.length >= 45 && data.subarray(0, 8).equals(Buffer.from('89504e470d0a1a0a', 'hex')) &&
      data.toString('ascii', 12, 16) === 'IHDR' && data.toString('ascii', data.length - 8, data.length - 4) === 'IEND',
    `Image ${index} has a damaged PNG header or end marker.`);
    return [data.readUInt32BE(16), data.readUInt32BE(20)];
  }
  check(data.length >= 8 && data.readUInt16BE(0) === 0xffd8 && data.readUInt16BE(data.length - 2) === 0xffd9,
    `Image ${index} has a damaged JPEG header or end marker.`);
  const frameMarkers = new Set([0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf]);
  for (let offset = 2; offset + 4 < data.length;) {
    if (data[offset] !== 0xff) break;
    const marker = data[offset + 1];
    if (marker === 0xff) {
      offset++;
      continue;
    }
    const length = data.readUInt16BE(offset + 2);
    if (length < 2 || offset + 2 + length > data.length || marker === 0xda) break;
    if (frameMarkers.has(marker) && length >= 8) return [data.readUInt16BE(offset + 7), data.readUInt16BE(offset + 5)];
    offset += 2 + length;
  }
  throw new Error(`Image ${index} has no readable JPEG frame.`);
}

function renderableNodes(document) {
  const nodes = document.nodes ?? [];
  const roots = document.scenes?.[document.scene ?? 0]?.nodes;
  check(roots?.length, 'The default scene has no root nodes.');
  const parents = new Map();
  function visit(index, parent) {
    check(nodes[index] && !parents.has(index), `Invalid, cyclic or duplicate active node ${index}.`);
    parents.set(index, parent);
    for (const child of nodes[index].children ?? []) visit(child, index);
  }
  for (const root of roots) visit(root, null);
  return parents;
}

function inspectMeshes(glb, parents) {
  const { document } = glb;
  const skinned = new Set();
  let triangles = 0;
  for (const index of parents.keys()) {
    const node = document.nodes[index];
    if (node.mesh === undefined) continue;
    const mesh = document.meshes?.[node.mesh];
    check(mesh?.primitives?.length, `Node ${index} has no renderable mesh.`);
    for (const primitive of mesh.primitives) {
      const position = getter(glb, primitive.attributes?.POSITION);
      check(position.type === 'VEC3', `Mesh ${node.mesh} has an invalid position accessor.`);
      const vertices = primitive.indices === undefined ? position.count : getter(glb, primitive.indices).count;
      const mode = primitive.mode ?? 4;
      check([4, 5, 6].includes(mode), `Mesh ${node.mesh} must use triangle primitives.`);
      check(vertices >= 3 && (mode !== 4 || vertices % 3 === 0), `Mesh ${node.mesh} has an invalid triangle count.`);
      triangles += mode === 4 ? vertices / 3 : vertices - 2;
      if (primitive.material !== undefined) {
        check(document.materials?.[primitive.material], `Mesh ${node.mesh} references a missing material.`);
      }
      if (node.skin !== undefined) {
        const joints = getter(glb, primitive.attributes.JOINTS_0);
        const weights = getter(glb, primitive.attributes.WEIGHTS_0);
        check(joints.type === 'VEC4' && weights.type === 'VEC4' &&
          joints.count === position.count && weights.count === position.count, `Mesh ${node.mesh} has invalid skin weights or joints.`);
        skinned.add(node.skin);
      }
    }
  }
  check(triangles > 0, 'Default scene has no triangles.');
  return { triangles, skinned };
}

function textureInfo(glb) {
  const { document } = glb;
  const images = (document.images ?? []).map((image, index) => {
    const [width, height] = imageDimensions(glb, image, index);
    check(width > 0 && height > 0, `Image ${index} has invalid dimensions.`);
    return { width, height, bytes: glb.views[image.bufferView].length };
  });
  for (const [index, texture] of (document.textures ?? []).entries()) {
    check(images[texture.source], `Texture ${index} references a missing image.`);
  }
  function checkMaterialTextures(value) {
    if (!value || typeof value !== 'object') return;
    for (const [key, child] of Object.entries(value)) {
      if (key === 'extras') continue;
      if (key.endsWith('Texture') && child && typeof child === 'object') {
        check(document.textures?.[child.index], `Material ${key} references a missing texture.`);
      } else checkMaterialTextures(child);
    }
  }
  for (const material of document.materials ?? []) checkMaterialTextures(material);
  return images;
}

export function summarizeGlb(glb) {
  const parents = renderableNodes(glb.document);
  const { triangles } = inspectMeshes(glb, parents);
  return {
    triangles,
    nodes: [...parents.keys()].map((index) => glb.document.nodes[index].name ?? `#${index}`),
    skins: (glb.document.skins ?? []).map((skin) => (skin.joints ?? []).map((index) => glb.document.nodes[index]?.name ?? `#${index}`)),
    animations: (glb.document.animations ?? []).map((animation) => animation.name ?? '(unnamed)'),
    images: textureInfo(glb),
  };
}

function validateSkeleton(glb, parents, skinned, requiredBones, bones) {
  const { document } = glb;
  const skinJoints = [...skinned].map((index) => {
    const skin = document.skins?.[index];
    check(skin?.joints?.length, `Missing or empty skin ${index}.`);
    const joints = new Set(skin.joints);
    check(joints.size === skin.joints.length && [...joints].every((joint) => parents.has(joint)),
      `Skin ${index} has duplicate or inactive joints.`);
    if (skin.inverseBindMatrices !== undefined) {
      const matrices = getter(glb, skin.inverseBindMatrices);
      check(matrices.type === 'MAT4' && matrices.componentType === 5126 && matrices.count >= joints.size,
        `Skin ${index} has invalid inverse bind matrices.`);
    }
    return joints;
  });
  const mapped = Object.fromEntries(requiredBones.map((role) => {
    const name = bones?.[role];
    const matches = [...parents.keys()].filter((index) => document.nodes[index].name === name);
    check(typeof name === 'string' && name.length && matches.length === 1,
      `Bone role ${role} needs one unique active node name.`);
    return [role, matches[0]];
  }));
  const uniqueJoints = new Set(Object.values(mapped));
  check(uniqueJoints.size === requiredBones.length, 'Bone roles must map to distinct joints.');
  const joints = skinJoints.find((skin) => [...uniqueJoints].every((index) => skin.has(index)));
  check(joints, 'No active skinned mesh uses all required joints in a single skeleton.');
  const limbs = requiredBones.includes('wingShoulderL') ? [
    ['foreUpper', 'foreLower', 'foreFoot'], ['hindUpper', 'hindLower', 'hindFoot'],
    ['wingShoulder', 'wingElbow', 'wingTip'],
  ] : [['upperArm', 'forearm', 'hand'], ['thigh', 'shin', 'foot']];
  const chains = [
    ['pelvis', 'spine', 'neck', 'head'],
    ...limbs.flatMap((limb) => ['L', 'R'].map((side) => limb.map((role) => `${role}${side}`))),
  ];
  if (mapped.tailBase !== undefined) chains.push(['tailBase', 'tailTip']);
  for (const chain of chains) {
    for (let index = 1; index < chain.length; index++) {
      const ancestor = mapped[chain[index - 1]];
      let parent = parents.get(mapped[chain[index]]);
      while (parent !== null && parent !== ancestor) parent = parents.get(parent);
      check(parent === ancestor, `${chain[index]} must descend from ${chain[index - 1]}.`);
    }
  }
  return { joints, mapped };
}

function validateClip(glb, clipName, joints) {
  const { document } = glb;
  const clips = (document.animations ?? []).filter(({ name }) => name === clipName);
  check(typeof clipName === 'string' && clipName.length && clips.length === 1 && clips[0].channels?.length,
    `Clip ${clipName ?? '(unmapped)'} is absent, empty or duplicated.`);
  const clip = clips[0];
  let animatedJoint = false;
  const channels = new Set();
  for (const channel of clip.channels) {
    const { node, path } = channel.target ?? {};
    const channelId = `${node}/${path}`;
    check(!channels.has(channelId) && document.nodes?.[node] && ['translation', 'rotation', 'scale', 'weights'].includes(path),
      `Clip ${clipName} has a broken or duplicate target channel.`);
    channels.add(channelId);
    const sampler = clip.samplers?.[channel.sampler];
    check(sampler, `Clip ${clipName} references a missing sampler.`);
    const input = getter(glb, sampler.input);
    const output = getter(glb, sampler.output);
    const keyStride = sampler.interpolation === 'CUBICSPLINE' ? 3 : 1;
    const outputType = { translation: 'VEC3', rotation: 'VEC4', scale: 'VEC3', weights: 'SCALAR' }[path];
    check([undefined, 'LINEAR', 'STEP', 'CUBICSPLINE'].includes(sampler.interpolation) &&
      input.type === 'SCALAR' && input.componentType === 5126 && output.type === outputType && output.componentType === 5126,
    `Clip ${clipName} has invalid sampler data.`);
    const outputWidth = output.count / (input.count * keyStride);
    check(Number.isInteger(outputWidth) && outputWidth >= 1 && (path === 'weights' || outputWidth === 1),
      `Clip ${clipName} has inconsistent input and output key counts.`);
    let previous = -Infinity;
    let changing = false;
    for (let key = 0; key < input.count; key++) {
      const time = input.floatAt(key, 0);
      check(Number.isFinite(time) && time >= 0 && time > previous, `Clip ${clipName} has invalid key times.`);
      previous = time;
    }
    for (let key = 0; key < output.count; key++) {
      for (let component = 0; component < output.countComponents; component++) {
        const value = output.floatAt(key, component);
        check(Number.isFinite(value), `Clip ${clipName} has non-finite key values.`);
        if (key >= keyStride && Math.abs(value - output.floatAt(key % keyStride, component)) > 0.00001) changing = true;
      }
    }
    if (changing && joints.has(node) && path !== 'weights') animatedJoint = true;
  }
  check(animatedJoint, `Clip ${clipName} has no changing skeletal transform channel.`);
}

export function validateGlb(bytes, glb, entry, spec, humanoidBones) {
  const parents = renderableNodes(glb.document);
  const { triangles, skinned } = inspectMeshes(glb, parents);
  const images = textureInfo(glb);
  check(bytes.length <= spec.maxMiB * 1024 * 1024, `Asset exceeds ${spec.maxMiB} MiB.`);
  check(triangles <= spec.maxTriangles, `Asset has ${triangles} triangles, above ${spec.maxTriangles}.`);
  check(images.length > 0 && glb.document.textures?.length > 0, 'Asset must include its PBR texture images.');
  for (const image of images) {
    check(Math.max(image.width, image.height) <= spec.maxTextureEdge, `Texture exceeds ${spec.maxTextureEdge}px on an edge.`);
  }

  const roles = spec.skeleton === 'humanoid' ? humanoidBones : spec.requiredBones ?? [];
  const skeleton = roles.length ? validateSkeleton(glb, parents, skinned, roles, entry.bones) : undefined;
  const mappedClips = spec.requiredClips.map((semantic) => entry.animations?.[semantic]);
  check(new Set(mappedClips).size === mappedClips.length, 'Required clip roles cannot share one animation.');
  for (const clip of mappedClips) validateClip(glb, clip, skeleton.joints);

  if (entry.mountNode) {
    const mounts = [...parents.keys()].filter((index) => glb.document.nodes[index].name === entry.mountNode);
    check(mounts.length === 1, `Expected one active mount node named ${entry.mountNode}.`);
    const mount = mounts[0];
    const node = glb.document.nodes[mount];
    check(node.mesh === undefined && node.skin === undefined && !skeleton.joints.has(mount), 'Mount must be a separate empty transform.');
    let parent = parents.get(mount);
    while (parent !== null && parent !== skeleton.mapped.spine) parent = parents.get(parent);
    check(parent !== null, 'Mount transform must follow the mapped spine joint.');
  }
  return { triangles, images: images.length, bytes: bytes.length, clips: mappedClips.length };
}

function encodeGlb(document, views) {
  let offset = 0;
  for (const [index, data] of views.entries()) {
    document.bufferViews[index].byteOffset = offset;
    document.bufferViews[index].byteLength = data.length;
    offset += align(data.length);
  }
  document.buffers[0].byteLength = offset;
  const json = Buffer.from(JSON.stringify(document));
  const jsonLength = align(json.length);
  const bytes = Buffer.alloc(28 + jsonLength + offset);
  bytes.write('glTF');
  bytes.writeUInt32LE(2, 4);
  bytes.writeUInt32LE(bytes.length, 8);
  bytes.writeUInt32LE(jsonLength, 12);
  bytes.writeUInt32LE(JSON_CHUNK, 16);
  bytes.fill(0x20, 20, 20 + jsonLength);
  json.copy(bytes, 20);
  bytes.writeUInt32LE(offset, 20 + jsonLength);
  bytes.writeUInt32LE(BIN_CHUNK, 24 + jsonLength);
  for (const [index, data] of views.entries()) data.copy(bytes, 28 + jsonLength + document.bufferViews[index].byteOffset);
  return bytes;
}

export function optimizeTextures(bytes, maxEdge) {
  const glb = readGlb(bytes);
  const { document, views } = glb;
  let edited = false;
  for (const [index, image] of (document.images ?? []).entries()) {
    const dimensions = imageDimensions(glb, image, index);
    if (Math.max(...dimensions) <= maxEdge) continue;
    check(!document.accessors?.some((accessor) => accessor.bufferView === image.bufferView ||
      accessor.sparse?.indices.bufferView === image.bufferView || accessor.sparse?.values.bufferView === image.bufferView),
    `Image ${index} overlaps an accessor buffer view.`);
    const format = image.mimeType === 'image/png' ? 'png' : 'jpeg';
    views[image.bufferView] = runImageMagick(views[image.bufferView], format, index, maxEdge);
    edited = true;
  }
  return edited ? encodeGlb(document, views) : bytes;
}

export function decodeTextures(glb) {
  for (const [index, image] of (glb.document.images ?? []).entries()) {
    const format = image.mimeType === 'image/png' ? 'png' : 'jpeg';
    runImageMagick(glb.views[image.bufferView], format, index);
  }
}

function runImageMagick(data, format, index, maxEdge) {
  const folder = mkdtempSync(join(tmpdir(), 'emberbound-texture-'));
  try {
    const input = join(folder, `input.${format}`);
    const output = join(folder, `output.${format}`);
    writeFileSync(input, data);
    const args = ['-regard-warnings', input];
    if (maxEdge) {
      args.push('-resize', `${maxEdge}x${maxEdge}>`, '-strip');
      if (format === 'jpeg') args.push('-quality', '85');
    }
    args.push(maxEdge ? output : 'null:');
    const result = spawnSync('magick', args, { timeout: 60_000, killSignal: 'SIGKILL', stdio: ['ignore', 'ignore', 'inherit'] });
    if (result.error) throw new Error(`Could not run ImageMagick 7 (magick) on image ${index}: ${result.error.message}`);
    check(result.status === 0, `Could not process image ${index}.`);
    return maxEdge ? readFileSync(output) : undefined;
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
}
