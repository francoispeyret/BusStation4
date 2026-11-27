// Sample the route, scenery and posed inhabitants directly in the original BS3 runtime.
const {BusDrive: drive, BusRoute: route, BusBiomes} = require('../../tests/game-runtime.cjs')().window;
const ids = [...BusBiomes.definitions.keys()];
const profile = [], inhabitants = [];
for (let lap = 1; lap <= ids.length; lap++) {
  const start = drive.roadZForLap(lap);
  for (const delta of [-31, -0.05, 0, 0.05, 17, 94, 252, 536]) {
    const z = start + delta;
    for (const offset of [-44, -15, -8, 0, 6.9, 9.1, 18.6, 43]) {
      profile.push({z, offset, biome: route.routeThemeAt(z, ids),
        height: route.terrainHeightAt(drive.roadX(z) + offset, z, ids),
        surface: route.surfaceColorAt(offset, z, ids), shoulder: route.shoulderColorAt(offset, z, ids),
        skyline: route.skylineScaleAt(z, ids)});
    }
  }
  const first = Math.floor(start / route.CHUNK);
  for (const index of [first, first + 1, first + 2, first + 3]) {
    const actors = route.biomeActorsInSection(index, ids).filter(a => a.motion);
    inhabitants.push({index, actors: actors.map(a => {
      const {x, y, z} = route.biomeActorPose(a, 5.2);
      return {anchorX: a.x - drive.roadX(a.z), anchorZ: a.z, pose: [x, y, z]};
    })});
  }
}
process.stdout.write(JSON.stringify({ids, profile, inhabitants}));
