import '@babylonjs/core/Animations/animatable'
import { FreeCamera } from '@babylonjs/core/Cameras/freeCamera'
import { Engine } from '@babylonjs/core/Engines/engine'
import { Vector3 } from '@babylonjs/core/Maths/math.vector'
import { Scene } from '@babylonjs/core/scene'
import { buildCourtyard } from './courtyard'
import { type GameModel, loadGameModel, loadRegistry, worldMount } from './models'
import { advanceFlight, canOccupy, clamp, movementDirection, slideOnGround, turnToward } from './motion'

export type Cadet = 'male' | 'female'
export type InputAction = 'forward' | 'back' | 'left' | 'right' | 'sprint' | 'jump' | 'ascend' | 'descend' | 'glide' | 'combat'
export type GameMode = 'ground' | 'mounted' | 'flying'

export interface GameState {
  loading: boolean
  started: boolean
  paused: boolean
  cadet: Cadet
  riderAvailable: boolean
  riderAnimation?: string
  dragonAvailable: boolean
  mode: GameMode
  speed: number
  altitude: number
  heading: number
  fps: number
  position: { x: number; y: number; z: number }
  notice: string
  nearDragon: boolean
}

export interface Game {
  start: (cadet: Cadet) => Promise<void>
  setInput: (action: InputAction, active: boolean) => void
  look: (dx: number, dy: number) => void
  interact: () => void
  resetLook: () => void
  setPaused: (paused: boolean) => void
  dispose: () => void
}

const inputByKey: Partial<Record<string, InputAction>> = {
  KeyW: 'forward',
  ArrowUp: 'forward',
  KeyS: 'back',
  ArrowDown: 'back',
  KeyA: 'left',
  ArrowLeft: 'left',
  KeyD: 'right',
  ArrowRight: 'right',
  ShiftLeft: 'sprint',
  ShiftRight: 'sprint',
  Space: 'jump',
  KeyR: 'ascend',
  KeyF: 'descend',
  KeyC: 'glide',
  KeyQ: 'combat',
}

const groundRadius = 0.36
const dragonRadius = 2.1
const normalPitch = 0.06

export function createGame(canvas: HTMLCanvasElement, callbacks: { onState?: (state: GameState) => void } = {}): Game {
  const engine = new Engine(canvas, !Engine.HasMajorPerformanceCaveat, { powerPreference: 'high-performance' })
  const softwareRenderer = /swiftshader|llvmpipe|softpipe|software|warp/i.test(engine.getGlInfo().renderer)
  const maxRenderEdge = softwareRenderer ? 704 : 1512
  const scene = new Scene(engine)
  const camera = new FreeCamera('training-camera', new Vector3(0, 5.4, -19), scene)
  const courtyard = buildCourtyard(scene, softwareRenderer)
  const flightArea = {
    bounds: courtyard.bounds,
    obstacles: courtyard.obstacles,
    footprint: dragonRadius,
    range: 112,
    ceiling: 54,
    wallClearance: 26.5,
  }
  camera.minZ = 0.08
  camera.maxZ = 250
  camera.fov = 0.93
  camera.setTarget(new Vector3(0, 4.2, 18))
  scene.activeCamera = camera

  const registry = loadRegistry()
  const player = new Vector3(courtyard.spawn.x, 0, courtyard.spawn.z)
  const dragon = new Vector3(courtyard.dragonPerch.x, 0, courtyard.dragonPerch.z)
  const touchInputs = new Set<InputAction>()
  const keyboard = new Set<string>()
  let rider: GameModel | undefined
  let dragonModel: GameModel | undefined
  let cadet: Cadet = 'male'
  let mode: GameMode = 'ground'
  let loading = false
  let started = false
  let paused = false
  let disposed = false
  let notice = ''
  let speed = 0
  let cameraYaw = 0
  let cameraPitch = normalPitch
  let playerYaw = 0
  let dragonYaw = Math.PI
  let dragonRoll = 0
  let yVelocity = 0
  let flightSpeed = 0
  let takeoffRemaining = 0
  let launchRemaining = 0
  let launchInProgress = false
  let landingRemaining = 0
  let combatRemaining = 0
  let stateElapsed = 0
  let setCameraImmediately = false
  let jumpRequested = false
  let combatRequested = false

  function actionHeld(action: InputAction) {
    if (touchInputs.has(action)) return true
    for (const key of keyboard) {
      if (inputByKey[key] === action) return true
    }
    return false
  }

  const dragonIsNear = () => Boolean(
    dragonModel?.mount && mode === 'ground' && Math.hypot(player.x - dragon.x, player.z - dragon.z) < 5.6,
  )

  function publishState() {
    if (!callbacks.onState || disposed) return
    const location = mode === 'ground' ? player : dragon
    callbacks.onState({
      loading,
      started,
      paused,
      cadet,
      riderAvailable: Boolean(rider),
      riderAnimation: rider?.animation,
      dragonAvailable: Boolean(dragonModel?.mount),
      mode,
      speed,
      altitude: mode === 'flying' ? dragon.y : 0,
      heading: (Math.round(cameraYaw * 180 / Math.PI) % 360 + 360) % 360,
      fps: Math.round(engine.getFps()),
      position: { x: location.x, y: location.y, z: location.z },
      notice,
      nearDragon: dragonIsNear(),
    })
  }

  function clearInputs() {
    touchInputs.clear()
    keyboard.clear()
    jumpRequested = false
    combatRequested = false
  }

  function setActionEdge(action: InputAction) {
    if (action === 'jump') jumpRequested = true
    if (action === 'combat') combatRequested = true
  }

  function setInput(action: InputAction, active: boolean) {
    if (!active) {
      touchInputs.delete(action)
      return
    }
    if (!started || paused || disposed || touchInputs.has(action)) return
    touchInputs.add(action)
    setActionEdge(action)
  }

  function noticeForAssets() {
    if (!rider && !dragonModel) return 'Courtyard access is open. Cadet and dragon models are pending.'
    if (!rider) return 'This cadet model is pending. Explore from first-person view.'
    if (!dragonModel) return 'The dragon model is pending. Explore the training grounds.'
    return 'Approach the dragon in the eastern court.'
  }

  async function start(nextCadet: Cadet) {
    if (loading || disposed) return
    loading = true
    started = false
    cadet = nextCadet
    mode = 'ground'
    paused = false
    notice = 'Preparing the courtyard.'
    clearInputs()
    publishState()

    rider?.dispose()
    dragonModel?.dispose()
    rider = undefined
    dragonModel = undefined

    const assets = await registry
    if (disposed) return
    const [loadedRider, loadedDragon] = await Promise.all([
      loadGameModel(scene, assets.get(`cadet-${cadet}`)),
      loadGameModel(scene, assets.get('black-dragon')),
    ])
    if (disposed) return

    rider = loadedRider
    dragonModel = loadedDragon
    player.set(courtyard.spawn.x, 0, courtyard.spawn.z)
    dragon.set(courtyard.dragonPerch.x, 0, courtyard.dragonPerch.z)
    cameraYaw = playerYaw = 0
    cameraPitch = normalPitch
    dragonYaw = Math.PI
    dragonRoll = yVelocity = flightSpeed = 0
    takeoffRemaining = launchRemaining = landingRemaining = combatRemaining = speed = 0
    launchInProgress = false
    setCameraImmediately = true
    loading = false
    started = true
    notice = noticeForAssets()
    rider?.play('idle')
    dragonModel?.play('idle')
    updateModels()
    updateCamera(0)
    publishState()
  }

  function interact() {
    if (!started || paused || disposed) return
    if (!dragonModel?.mount) {
      notice = 'Dragon interactions open when its local rig and mount attachment are ready.'
    } else if (mode === 'flying') {
      notice = 'Hold descend over a clear part of the courtyard to land before dismounting.'
    } else if (landingRemaining > 0) {
      notice = 'Wait for the dragon to settle.'
    } else if (mode === 'mounted') {
      const positions = [1, -1].map((side) => ({
        x: dragon.x + Math.cos(dragonYaw) * 3.15 * side,
        z: dragon.z - Math.sin(dragonYaw) * 3.15 * side,
      }))
      const exit = positions.find((point) => canOccupy(point, groundRadius, courtyard.bounds, courtyard.obstacles))
      if (exit) {
        player.set(exit.x, 0, exit.z)
        playerYaw = dragonYaw
        speed = 0
        mode = 'ground'
        setCameraImmediately = true
        notice = 'Dismounted.'
      } else {
        notice = 'Move the dragon to leave space for dismounting.'
      }
    } else if (dragonIsNear()) {
      cameraYaw = turnToward(cameraYaw, dragonYaw, 12, 0.8)
      mode = 'mounted'
      speed = 0
      yVelocity = 0
      setCameraImmediately = true
      notice = 'Mounted. Jump to take off.'
    } else {
      notice = 'Approach the dragon to mount.'
    }
    publishState()
  }

  function look(dx: number, dy: number) {
    if (!started || paused || disposed || !Number.isFinite(dx) || !Number.isFinite(dy)) return
    cameraYaw += clamp(dx, -500, 500) * 0.004
    cameraPitch = clamp(cameraPitch - clamp(dy, -500, 500) * 0.004, -0.61, 0.60)
  }

  function resetLook() {
    cameraYaw = mode === 'ground' ? playerYaw : dragonYaw
    cameraPitch = normalPitch
    setCameraImmediately = true
  }

  function setPaused(nextPaused: boolean) {
    if (disposed) return
    paused = nextPaused
    scene.animationsEnabled = !paused
    if (paused) clearInputs()
    publishState()
  }

  function groundObstacles() {
    return dragonModel?.mount
      ? [...courtyard.obstacles, { x: dragon.x, z: dragon.z, halfWidth: 1.25, halfDepth: 1.6 }]
      : courtyard.obstacles
  }

  function stepRider(dt: number, forward: number, side: number, sprint: boolean) {
    const direction = movementDirection(forward, side, cameraYaw)
    const movementSpeed = sprint ? 7.1 : 3.45
    const next = slideOnGround(
      player, direction.x * movementSpeed * dt, direction.z * movementSpeed * dt,
      groundRadius, courtyard.bounds, groundObstacles(),
    )
    speed = Math.hypot(next.x - player.x, next.z - player.z) / dt
    player.x = next.x
    player.z = next.z
    if (forward || side) playerYaw = turnToward(playerYaw, Math.atan2(direction.x, direction.z), 14, dt)
    if (jumpRequested && player.y === 0) yVelocity = 5.4
    if (yVelocity || player.y > 0) {
      yVelocity -= 15.5 * dt
      player.y = Math.max(0, player.y + yVelocity * dt)
      if (player.y === 0) yVelocity = 0
    }
    if (combatRequested && rider && player.y === 0) combatRemaining = rider.seconds('combat', 0.65)
    combatRemaining = Math.max(0, combatRemaining - dt)
    if (combatRemaining > 0) rider?.play('combat', false)
    else rider?.play(speed > 5 ? 'run' : speed > 0.1 ? 'walk' : 'idle')
    if (landingRemaining > 0) {
      landingRemaining = Math.max(0, landingRemaining - dt)
      if (landingRemaining === 0) dragonModel?.play('idle')
    }
  }

  function stepMounted(dt: number, forward: number, side: number, sprint: boolean) {
    if (landingRemaining > 0) {
      landingRemaining = Math.max(0, landingRemaining - dt)
      if (landingRemaining === 0) dragonModel?.play('idle')
      return
    }

    if (jumpRequested) {
      takeoffRemaining = dragonModel?.seconds('spread', 0.6) ?? 0.6
      dragonModel?.play('spread', false)
      mode = 'flying'
      flightSpeed = 0
      launchInProgress = true
      notice = 'Taking off. Hold descend over the clear courtyard to land.'
      publishState()
      return
    }

    const direction = movementDirection(forward, side, cameraYaw)
    const movementSpeed = sprint ? 6.3 : 3.6
    const next = slideOnGround(
      dragon, direction.x * movementSpeed * dt, direction.z * movementSpeed * dt,
      dragonRadius, courtyard.bounds, courtyard.obstacles,
    )
    speed = Math.hypot(next.x - dragon.x, next.z - dragon.z) / dt
    dragon.x = next.x
    dragon.z = next.z
    if (forward || side) dragonYaw = turnToward(dragonYaw, Math.atan2(direction.x, direction.z), 6, dt)
    dragonModel?.play(speed > 0.1 ? 'walk' : 'idle')
    rider?.play('idle')
  }

  function stepFlight(dt: number, forward: number, side: number, sprint: boolean) {
    const gliding = actionHeld('glide')
    const climbing = actionHeld('ascend') || actionHeld('jump')
    const descending = actionHeld('descend')
    if (takeoffRemaining > 0) {
      takeoffRemaining = Math.max(0, takeoffRemaining - dt)
      if (takeoffRemaining > 0) return
      dragonModel?.play('takeoff', false)
      launchRemaining = dragonModel?.seconds('takeoff', 0.8) ?? 0.8
    }

    launchRemaining = Math.max(0, launchRemaining - dt)
    const takingOff = launchInProgress && !descending
    cameraYaw += side * 0.95 * dt
    const desiredYaw = cameraYaw + side * 0.18
    dragonYaw = turnToward(dragonYaw, desiredYaw, takingOff ? 2 : 3.2, dt)
    dragonRoll += (-side * 0.24 - dragonRoll) * (1 - Math.exp(-4 * dt))
    const targetSpeed = descending ? (forward > 0 ? 6.2 : 0) : takingOff ? 4.2 : forward < 0 ? 5.5 : sprint ? 19 : gliding ? 15 : 12
    flightSpeed += (targetSpeed - flightSpeed) * (1 - Math.exp(-2.5 * dt))
    const verticalSpeed = descending ? -6.4 : takingOff ? 6 : climbing ? 5.8 : gliding && dragon.y > 2.7 ? -0.8 : 0
    const next = advanceFlight(dragon, {
      x: Math.sin(dragonYaw) * flightSpeed * dt,
      y: verticalSpeed * dt,
      z: Math.cos(dragonYaw) * flightSpeed * dt,
    }, flightArea)
    dragon.set(next.x, next.y, next.z)
    if (descending || (launchRemaining === 0 && dragon.y >= 7)) launchInProgress = false
    speed = flightSpeed

    if (descending && dragon.y === 0 && next.canLandHere) {
      mode = 'mounted'
      landingRemaining = dragonModel?.seconds('land', 0.7) ?? 0.7
      dragonRoll = 0
      dragonModel?.play('land', false)
      notice = 'Landed. Interact to dismount.'
      speed = 0
      publishState()
    } else if (descending && !next.canLandHere && dragon.y <= flightArea.wallClearance) {
      notice = 'Find a clear landing zone inside the courtyard.'
      dragonModel?.play('flight')
    } else if (!takingOff) {
      dragonModel?.play(gliding ? 'glide' : 'flight')
    }
  }

  function updateModels() {
    if (dragonModel) {
      dragonModel.root.position.copyFrom(dragon)
      dragonModel.root.rotation.set(0, dragonYaw, dragonRoll)
    }
    if (!rider) return
    if (mode === 'ground' || !dragonModel) {
      rider.root.position.copyFrom(player)
      rider.root.rotation.set(0, playerYaw, 0)
    } else {
      rider.root.position.copyFrom(worldMount(dragonModel))
      rider.root.rotation.set(0, dragonYaw, dragonRoll)
    }
  }

  function updateCamera(dt: number) {
    const direction = new Vector3(
      Math.sin(cameraYaw) * Math.cos(cameraPitch),
      Math.sin(cameraPitch),
      Math.cos(cameraYaw) * Math.cos(cameraPitch),
    )
    const riding = mode !== 'ground'
    if (!riding && !rider) {
      camera.position.set(player.x, player.y + 1.82, player.z)
      camera.setTarget(camera.position.add(direction))
    } else {
      const position = riding ? dragon : player
      const pivot = new Vector3(position.x, position.y + (riding ? 3.4 : 1.45), position.z)
      let distance = riding ? 9.4 : 4.1
      const away = new Vector3(-direction.x, 0.31 - direction.y, -direction.z)
      if (mode !== 'flying') {
        for (let offset = 0.45; offset <= distance; offset += 0.25) {
          const point = { x: pivot.x + away.x * offset, z: pivot.z + away.z * offset }
          if (!canOccupy(point, 0.18, courtyard.bounds, courtyard.obstacles)) {
            distance = Math.max(0.25, offset - 0.26)
            break
          }
        }
      }
      const targetPosition = pivot.add(away.scale(distance))
      targetPosition.y = Math.max(0.55, targetPosition.y)
      if (setCameraImmediately) camera.position.copyFrom(targetPosition)
      else Vector3.LerpToRef(camera.position, targetPosition, 1 - Math.exp(-12 * dt), camera.position)
      camera.setTarget(pivot.add(direction.scale(2.1)))
    }
    setCameraImmediately = false
  }

  function frame() {
    const elapsed = clamp(engine.getDeltaTime() / 1000, 0, 0.22)
    if (elapsed > 0 && started && !paused) {
      const forward = Number(actionHeld('forward')) - Number(actionHeld('back'))
      const side = Number(actionHeld('right')) - Number(actionHeld('left'))
      const sprint = actionHeld('sprint')
      const steps = Math.ceil(elapsed / 0.04)
      const dt = elapsed / steps
      for (let step = 0; step < steps; step += 1) {
        if (mode === 'ground') stepRider(dt, forward, side, sprint)
        else if (mode === 'mounted') stepMounted(dt, forward, side, sprint)
        else stepFlight(dt, forward, side, sprint)
        jumpRequested = combatRequested = false
      }
      updateModels()
      updateCamera(elapsed)
    }
    scene.render()
    stateElapsed += elapsed
    if (stateElapsed >= 0.15) {
      stateElapsed = 0
      publishState()
    }
  }

  function handleKeyDown(event: KeyboardEvent) {
    if (!started || paused || event.altKey || event.ctrlKey || event.metaKey) return
    const target = event.target
    if (target instanceof HTMLElement && (
      target.matches('input, textarea, select, [contenteditable="true"]') ||
      (target.matches('button, a') && event.code === 'Space')
    )) return
    const action = inputByKey[event.code]
    if (action) {
      event.preventDefault()
      if (!keyboard.has(event.code)) {
        keyboard.add(event.code)
        setActionEdge(action)
      }
    } else if (event.code === 'KeyE' && !event.repeat) {
      event.preventDefault()
      interact()
    }
  }

  function handleKeyUp(event: KeyboardEvent) {
    keyboard.delete(event.code)
  }

  function resize() {
    const edge = Math.max(canvas.clientWidth, canvas.clientHeight)
    engine.setHardwareScalingLevel(Math.max(1 / Math.min(window.devicePixelRatio || 1, 1.35), edge / maxRenderEdge))
    engine.resize()
  }

  const resizeObserver = new ResizeObserver(resize)
  resizeObserver.observe(canvas)
  window.addEventListener('keydown', handleKeyDown)
  window.addEventListener('keyup', handleKeyUp)
  window.addEventListener('blur', clearInputs)
  document.addEventListener('visibilitychange', clearInputs)
  resize()
  engine.runRenderLoop(frame)
  publishState()

  return {
    start,
    setInput,
    look,
    interact,
    resetLook,
    setPaused,
    dispose: () => {
      if (disposed) return
      disposed = true
      clearInputs()
      resizeObserver.disconnect()
      window.removeEventListener('keydown', handleKeyDown)
      window.removeEventListener('keyup', handleKeyUp)
      window.removeEventListener('blur', clearInputs)
      document.removeEventListener('visibilitychange', clearInputs)
      rider?.dispose()
      dragonModel?.dispose()
      scene.dispose()
      engine.dispose()
    },
  }
}
