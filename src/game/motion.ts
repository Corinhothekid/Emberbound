export interface GroundPoint {
  x: number
  z: number
}

export interface GroundBounds {
  minX: number
  maxX: number
  minZ: number
  maxZ: number
}

export interface Obstacle extends GroundPoint {
  halfWidth: number
  halfDepth: number
}

export interface AirPoint extends GroundPoint {
  y: number
}

export interface FlightArea {
  bounds: GroundBounds
  obstacles: readonly Obstacle[]
  footprint: number
  range: number
  ceiling: number
  wallClearance: number
}

export const clamp = (value: number, min: number, max: number) => Math.max(min, Math.min(max, value))

export function canOccupy(point: GroundPoint, radius: number, bounds: GroundBounds, obstacles: readonly Obstacle[]) {
  if (
    point.x < bounds.minX + radius || point.x > bounds.maxX - radius ||
    point.z < bounds.minZ + radius || point.z > bounds.maxZ - radius
  ) return false

  return obstacles.every((obstacle) => {
    const x = Math.max(0, Math.abs(point.x - obstacle.x) - obstacle.halfWidth)
    const z = Math.max(0, Math.abs(point.z - obstacle.z) - obstacle.halfDepth)
    return x * x + z * z >= radius * radius
  })
}

export function slideOnGround(
  point: GroundPoint,
  dx: number,
  dz: number,
  radius: number,
  bounds: GroundBounds,
  obstacles: readonly Obstacle[],
) {
  const x = canOccupy({ x: point.x + dx, z: point.z }, radius, bounds, obstacles)
    ? point.x + dx
    : point.x
  const z = canOccupy({ x, z: point.z + dz }, radius, bounds, obstacles) ? point.z + dz : point.z
  return { x, z }
}

export function turnToward(current: number, target: number, speed: number, dt: number) {
  const difference = Math.atan2(Math.sin(target - current), Math.cos(target - current))
  return current + difference * (1 - Math.exp(-speed * dt))
}

export function movementDirection(forward: number, side: number, yaw: number) {
  const length = Math.max(1, Math.hypot(forward, side))
  return {
    x: (Math.sin(yaw) * forward + Math.cos(yaw) * side) / length,
    z: (Math.cos(yaw) * forward - Math.sin(yaw) * side) / length,
  }
}

export function advanceFlight(origin: AirPoint, movement: AirPoint, area: FlightArea) {
  const canLand = (location: GroundPoint) => canOccupy(location, area.footprint, area.bounds, area.obstacles)
  const destination = {
    x: clamp(origin.x + movement.x, -area.range, area.range),
    z: clamp(origin.z + movement.z, -area.range, area.range),
  }
  const groundPosition = origin.y >= area.wallClearance || canLand(destination) ? destination : origin
  const canLandHere = canLand(groundPosition)
  const minimumAltitude = canLandHere ? 0 : Math.min(origin.y, area.wallClearance)

  return {
    x: groundPosition.x,
    z: groundPosition.z,
    y: clamp(origin.y + movement.y, minimumAltitude, area.ceiling),
    canLandHere,
  }
}
