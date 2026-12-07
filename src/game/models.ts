import type { AnimationGroup } from '@babylonjs/core/Animations/animationGroup'
import type { AssetContainer } from '@babylonjs/core/assetContainer'
import { LoadAssetContainerAsync } from '@babylonjs/core/Loading/sceneLoader'
import { Vector3 } from '@babylonjs/core/Maths/math.vector'
import { TransformNode } from '@babylonjs/core/Meshes/transformNode'
import type { Scene } from '@babylonjs/core/scene'

interface RegistryAsset {
  id: string
  status: string
  file: string
  scale?: number
  yawOffsetDegrees?: number
  animations: Record<string, string>
  mountNode?: string
}

const baseUrl = new URL(import.meta.env.BASE_URL, document.baseURI)

export async function loadRegistry() {
  try {
    const response = await fetch(new URL('assets/registry.json', baseUrl))
    if (!response.ok) throw new Error(`Registry request returned HTTP ${response.status}`)
    const registry = await response.json() as { version: number; assets: RegistryAsset[] }
    if (registry.version !== 1 || !Array.isArray(registry.assets)) {
      throw new Error('Unrecognized asset registry format')
    }
    return new Map(registry.assets.map((asset) => [asset.id, asset]))
  } catch (error) {
    console.warn('Emberbound asset registry is unavailable.', error)
    return new Map<string, RegistryAsset>()
  }
}

export interface GameModel {
  root: TransformNode
  mount?: TransformNode
  readonly animation?: string
  play: (name: string, loop?: boolean) => void
  seconds: (name: string, defaultDuration: number) => number
  dispose: () => void
}

export async function loadGameModel(scene: Scene, asset?: RegistryAsset): Promise<GameModel | undefined> {
  if (asset?.status !== 'ready' || !/^assets\/models\/[a-z0-9-]+\.glb$/i.test(asset.file)) {
    return undefined
  }

  let container: AssetContainer | undefined
  let root: TransformNode | undefined
  try {
    await import('@babylonjs/loaders/glTF')
    if (scene.isDisposed) return undefined
    container = await LoadAssetContainerAsync(new URL(asset.file, baseUrl).href, scene)
    if (scene.isDisposed) {
      container.dispose()
      return undefined
    }
    if (container.skeletons.length === 0 || !container.meshes.some((mesh) => mesh.skeleton)) {
      throw new Error('Asset has no skinned mesh')
    }

    const clips = new Map<string, AnimationGroup>()
    for (const [name, filename] of Object.entries(asset.animations)) {
      const group = container.animationGroups.find((candidate) => candidate.name === filename)
      if (!group) throw new Error(`Mapped animation "${filename}" is absent from the GLB`)
      clips.set(name, group)
    }
    const isDragon = asset.id === 'black-dragon'
    const requiredClips = isDragon
      ? ['idle', 'walk', 'spread', 'takeoff', 'flight', 'glide', 'land']
      : ['idle', 'walk', 'run', 'combat']
    const missingClip = requiredClips.find((name) => !clips.has(name))
    if (missingClip) throw new Error(`Missing required "${missingClip}" animation mapping`)
    const mount = [...container.transformNodes, ...container.meshes].find((node) => node.name === asset.mountNode)
    if (isDragon && !mount) throw new Error(`Missing mount attachment "${asset.mountNode ?? 'rider_mount'}"`)

    const modelContainer = container
    const modelRoot = new TransformNode(asset.id, scene)
    root = modelRoot
    const orientation = new TransformNode(`${asset.id}-orientation`, scene)
    orientation.parent = modelRoot
    modelContainer.addAllToScene()
    for (const node of modelContainer.rootNodes) {
      if (node instanceof TransformNode) node.parent = orientation
    }
    orientation.scaling.setAll(asset.scale ?? 1)
    orientation.rotation.y = (asset.yawOffsetDegrees ?? 0) * Math.PI / 180
    for (const mesh of modelContainer.meshes) {
      mesh.isPickable = false
      mesh.receiveShadows = true
    }
    for (const group of modelContainer.animationGroups) group.stop()

    let current: AnimationGroup | undefined
    let currentName: string | undefined
    const play = (name: string, loop = true) => {
      const next = clips.get(name)
      if (!next || next === current) return
      current?.stop()
      current = next
      currentName = name
      next.start(loop)
    }

    return {
      root: modelRoot,
      mount,
      get animation() { return current?.isPlaying ? currentName : undefined },
      play,
      seconds: (name, defaultDuration) => {
        const group = clips.get(name)
        const frameRate = group?.targetedAnimations[0]?.animation.framePerSecond
        return group && frameRate ? Math.max(0.1, (group.to - group.from) / frameRate) : defaultDuration
      },
      dispose: () => {
        modelContainer.dispose()
        modelRoot.dispose()
      },
    }
  } catch (error) {
    container?.dispose()
    root?.dispose()
    console.warn(`Emberbound could not load ${asset.id}.`, error)
    return undefined
  }
}

export function worldMount(model: GameModel) {
  model.root.computeWorldMatrix(true)
  model.mount?.computeWorldMatrix(true)
  const position = model.mount?.getAbsolutePosition()
  return position ? position.clone() : Vector3.Zero()
}
