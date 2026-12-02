# Ocean Explorer

Dive a bathysphere, photograph fish, sell the evidence, upgrade, go deeper.

## Build the IPA (GitHub Actions)

1. Create a new GitHub repo and upload **everything in this folder** (not the zip itself).
   - The workflow must end up at `.github/workflows/build.yml`. That folder is hidden on iOS/macOS,
     so if it didn't upload: in GitHub choose Add file > Create new file, type
     `.github/workflows/build.yml` as the name, and paste in the contents of
     `github-workflow-build.yml` from this folder.
2. Open the repo's **Actions** tab. The "Build IPA" workflow runs on every push
   (or press "Run workflow").
3. When it's green, open the run and download the **OceanExplorer-ipa** artifact.
   Unzip it to get `OceanExplorer.ipa` (unsigned, which is what LiveContainer wants).
4. Import the IPA in LiveContainer.

The Xcode project is generated in CI from `project.yml` by XcodeGen, so there is no
.xcodeproj to maintain. Change the bundle ID in `project.yml` if you like.

## How to play

- Drag anywhere: the bathysphere swims toward your finger.
- Fish inside the viewfinder brackets AND inside your floodlight can be photographed.
  The brackets turn green when a shot is possible. Centered fish = more stars.
- You can hold one photo per species per dive (upgrade the Memory Card for more).
  A better shot of a species you already hold replaces the old one.
- Surface to sell. The first photo ever of a species pays double.
- Run out of oxygen and you get towed up, but the film is water damaged (half price).
- Deeper = darker water and rarer fish. Glowing creatures can be spotted from far away.

## Tweaking

- Species, depths, values, rarity: `Sources/Species.swift`
  (if an emoji fish swims backwards, flip its `faces:` value)
- Upgrade prices and levels: `Sources/GameState.swift`
- Depth scale (`pxPerM`), world width, darkness curve: `Sources/GameScene.swift`
