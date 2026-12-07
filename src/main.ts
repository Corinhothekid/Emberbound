import type { Game, GameState, InputAction } from './game';
import { interfaceMarkup } from './ui/interface';
import './ui/styles.css';

function element<T extends HTMLElement = HTMLElement>(selector: string): T {
  const result = document.querySelector<T>(selector);
  if (!result) throw new Error(`Missing interface element ${selector}`);
  return result;
}

element('#app').innerHTML = interfaceMarkup;

const shell = element('[data-testid="app"]');
const briefing = element('.briefing');
const training = element('.training');
const canvas = element<HTMLCanvasElement>('.game-canvas');
const form = element<HTMLFormElement>('.selection-form');
const launch = element<HTMLButtonElement>('.launch-button');
const launchError = element('.launch-error');
const loading = element('.loading-screen');
const pause = element<HTMLButtonElement>('[data-testid="pause"]');
const dialog = element<HTMLDialogElement>('.dialog-panel');
const dialogTitle = element('#dialog-title');
const controlsContent = element('.controls-content');
const pauseContent = element('.pause-content');
const resume = element('.resume-button');
const gameStatus = element('[data-testid="game-status"]');
const modeStatus = element('.mode-status');
const cameraStatus = element('.camera-status');
const headingStatus = element('.heading-status');
const needle = element('.compass-needle');
const cadetStatus = element('.cadet-status');
const riderStatus = element('.rider-status');
const dragonStatus = element('.dragon-status');
const flightStatus = element('.flight-status');
const notice = element('.game-notice');
const groundKey = element('.ground-key');
const combatKey = element('.combat-key');
const dragonKey = element('.dragon-key');
const flightKeys = element('.flight-keys');
const spaceLabel = element('.space-key-label');
const joystick = element<HTMLButtonElement>('.joystick');
const jump = element<HTMLButtonElement>('[data-input="jump"]');
const sprint = element<HTMLButtonElement>('[data-input="sprint"]');
const combat = element<HTMLButtonElement>('[data-input="combat"]');
const ascend = element<HTMLButtonElement>('[data-input="ascend"]');
const descend = element<HTMLButtonElement>('[data-input="descend"]');
const glide = element<HTMLButtonElement>('[data-input="glide"]');
const interact = element<HTMLButtonElement>('[data-testid="touch-interact"]');

let game: Game | undefined;
let latest: GameState | undefined;
let cameraPointer: { id: number; x: number; y: number } | undefined;
let movementPointer: number | undefined;

const compassPoints = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];

function showScreen(screen: 'briefing' | 'training') {
  shell.dataset.screen = screen;
  briefing.hidden = screen !== 'briefing';
  training.hidden = screen !== 'training';
  pause.hidden = screen !== 'training';
}

function updateState(state: GameState) {
  latest = state;
  loading.hidden = !state.loading;
  const onGround = state.mode === 'ground';
  const mounted = state.mode === 'mounted';
  const flying = state.mode === 'flying';
  const thirdPerson = !onGround || state.riderAvailable;

  gameStatus.dataset.mode = state.mode;
  gameStatus.dataset.camera = thirdPerson ? 'third-person' : 'first-person';
  gameStatus.dataset.riderAnimation = state.riderAnimation ?? '';
  gameStatus.dataset.ready = String(state.started && !state.loading);
  gameStatus.dataset.loading = String(state.loading);
  gameStatus.dataset.x = state.position.x.toFixed(3);
  gameStatus.dataset.y = state.position.y.toFixed(3);
  gameStatus.dataset.z = state.position.z.toFixed(3);
  gameStatus.dataset.speed = state.speed.toFixed(2);
  gameStatus.dataset.heading = state.heading.toFixed(1);
  gameStatus.dataset.fps = state.fps.toFixed(1);
  modeStatus.textContent = flying ? 'In flight' : mounted ? 'Mounted' : 'On foot';
  cameraStatus.textContent = thirdPerson ? 'Third person' : 'First person';
  cadetStatus.textContent = state.cadet === 'male' ? 'Male cadet' : 'Female cadet';
  riderStatus.textContent = state.riderAvailable ? 'Cadet model loaded' : 'Cadet model pending';
  dragonStatus.textContent = state.dragonAvailable ? 'Dragon model loaded' : 'Dragon model pending';
  flightStatus.hidden = !flying;
  flightStatus.textContent = `${Math.round(state.altitude)} m altitude`;

  const degrees = Math.round(state.heading + 360) % 360;
  const cardinal = compassPoints[Math.round(degrees / 45) % compassPoints.length];
  headingStatus.textContent = `${cardinal} ${String(degrees).padStart(3, '0')}°`;
  needle.style.rotate = `${-degrees}deg`;
  notice.hidden = !state.notice;
  if (notice.textContent !== state.notice) notice.textContent = state.notice;

  groundKey.hidden = !onGround;
  combatKey.hidden = !onGround || !state.riderAvailable;
  dragonKey.hidden = !state.dragonAvailable;
  flightKeys.hidden = !flying;
  spaceLabel.textContent = mounted ? 'Take off' : 'Jump';
  spaceLabel.parentElement!.hidden = flying;
  sprint.textContent = flying ? 'Boost' : 'Sprint';
  jump.hidden = flying;
  jump.textContent = mounted ? 'Take off' : 'Jump';
  combat.hidden = !onGround || !state.riderAvailable;
  ascend.hidden = !flying;
  descend.hidden = !flying;
  glide.hidden = !flying;
  interact.hidden = !state.dragonAvailable || flying || (onGround && !state.nearDragon);
  interact.textContent = mounted ? 'Dismount' : 'Mount';
}

form.addEventListener('submit', async (event) => {
  event.preventDefault();
  const cadet = new FormData(form).get('cadet') === 'female' ? 'female' : 'male';
  launch.disabled = true;
  pause.disabled = true;
  launchError.hidden = true;
  showScreen('training');
  loading.hidden = false;

  try {
    const { createGame } = await import('./game');
    game = createGame(canvas, { onState: updateState });
    await game.start(cadet);
    if (dialog.open) game.setPaused(true);
    else canvas.focus({ preventScroll: true });
  } catch (error) {
    game?.dispose();
    game = undefined;
    showScreen('briefing');
    launchError.textContent = 'The courtyard failed to load. Enable WebGL in your browser and try again.';
    launchError.hidden = false;
    console.error(error);
  } finally {
    launch.disabled = false;
    pause.disabled = false;
    loading.hidden = true;
  }
});

function resetTouchMovement() {
  movementPointer = undefined;
  joystick.style.removeProperty('--move-x');
  joystick.style.removeProperty('--move-y');
  for (const action of ['forward', 'back', 'left', 'right'] as const) {
    game?.setInput(action, false);
  }
}

function showDialog(kind: 'controls' | 'pause') {
  if (dialog.open) return;
  controlsContent.hidden = kind !== 'controls';
  pauseContent.hidden = kind !== 'pause';
  dialogTitle.textContent = kind === 'controls' ? 'Controls' : 'Training paused';
  cameraPointer = undefined;
  resetTouchMovement();
  game?.setPaused(true);
  dialog.showModal();
  if (kind === 'pause') resume.focus();
}

element('[data-testid="controls"]').addEventListener('click', () => showDialog('controls'));
pause.addEventListener('click', () => showDialog('pause'));
resume.addEventListener('click', () => dialog.close());
element('.close-button').addEventListener('click', () => dialog.close());

dialog.addEventListener('close', () => {
  game?.setPaused(false);
  if (game) canvas.focus({ preventScroll: true });
});

element('.return-button').addEventListener('click', () => {
  resetTouchMovement();
  game?.dispose();
  game = undefined;
  latest = undefined;
  showScreen('briefing');
  dialog.close();
  launch.focus({ preventScroll: true });
});

element('.brand').addEventListener('click', (event) => {
  event.preventDefault();
  if (game && !pause.disabled) showDialog('pause');
});

document.addEventListener('keydown', (event) => {
  if (event.key !== 'Escape' || !game || dialog.open || latest?.loading) return;
  event.preventDefault();
  showDialog('pause');
});

canvas.addEventListener('contextmenu', (event) => event.preventDefault());
canvas.addEventListener('pointerdown', (event) => {
  if (event.button !== 0 || cameraPointer || !game || dialog.open) return;
  canvas.focus({ preventScroll: true });
  cameraPointer = { id: event.pointerId, x: event.clientX, y: event.clientY };
  canvas.setPointerCapture(event.pointerId);
});
canvas.addEventListener('pointermove', (event) => {
  if (cameraPointer?.id !== event.pointerId) return;
  game?.look(event.clientX - cameraPointer.x, event.clientY - cameraPointer.y);
  cameraPointer.x = event.clientX;
  cameraPointer.y = event.clientY;
});
for (const type of ['pointerup', 'pointercancel', 'lostpointercapture'] as const) {
  canvas.addEventListener(type, (event) => {
    if (cameraPointer?.id === event.pointerId) cameraPointer = undefined;
  });
}

function updateTouchMovement(event: PointerEvent) {
  const bounds = joystick.getBoundingClientRect();
  const radius = bounds.width * 0.32;
  const dx = event.clientX - (bounds.left + bounds.width / 2);
  const dy = event.clientY - (bounds.top + bounds.height / 2);
  const scale = Math.max(radius, Math.hypot(dx, dy));
  const x = dx / scale;
  const y = dy / scale;
  joystick.style.setProperty('--move-x', `${x * radius}px`);
  joystick.style.setProperty('--move-y', `${y * radius}px`);
  game?.setInput('right', x > 0.27);
  game?.setInput('left', x < -0.27);
  game?.setInput('back', y > 0.27);
  game?.setInput('forward', y < -0.27);
}

joystick.addEventListener('pointerdown', (event) => {
  if (event.button !== 0 || movementPointer !== undefined || !game) return;
  movementPointer = event.pointerId;
  joystick.setPointerCapture(event.pointerId);
  updateTouchMovement(event);
});
joystick.addEventListener('pointermove', (event) => {
  if (event.pointerId === movementPointer) updateTouchMovement(event);
});
for (const type of ['pointerup', 'pointercancel', 'lostpointercapture'] as const) {
  joystick.addEventListener(type, (event) => {
    if (event.pointerId === movementPointer) resetTouchMovement();
  });
}

for (const button of [sprint, jump, combat, ascend, descend, glide]) {
  const action = button.dataset.input as InputAction;
  let actionPointer: number | undefined;
  button.addEventListener('pointerdown', (event) => {
    if (event.button !== 0 || actionPointer !== undefined || !game) return;
    actionPointer = event.pointerId;
    button.setPointerCapture(event.pointerId);
    game.setInput(action, true);
  });
  for (const type of ['pointerup', 'pointercancel', 'lostpointercapture'] as const) {
    button.addEventListener(type, (event) => {
      if (event.pointerId !== actionPointer) return;
      actionPointer = undefined;
      game?.setInput(action, false);
    });
  }
  button.addEventListener('click', (event) => {
    if (event.detail || !game) return;
    const activeGame = game;
    activeGame.setInput(action, true);
    window.setTimeout(() => {
      if (game === activeGame) game.setInput(action, false);
    }, 75);
  });
}

interact.addEventListener('click', () => game?.interact());
window.addEventListener('blur', resetTouchMovement);
