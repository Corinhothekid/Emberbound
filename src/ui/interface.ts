export const interfaceMarkup = `
  <main class="app-shell" data-testid="app" data-screen="briefing">
    <div class="briefing-art" aria-hidden="true"></div>
    <section class="training" aria-label="Courtyard simulation" hidden>
      <canvas class="game-canvas" data-testid="game-canvas" tabindex="0" aria-label="Courtyard. Drag to rotate the camera."></canvas>
      <div class="play-vignette" aria-hidden="true"></div>
      <div class="game-hud">
        <div class="game-location glass">
          <p class="eyebrow"><i class="ember-dot" aria-hidden="true"></i> Live training</p>
          <h1>The Basalt Court</h1>
          <div class="game-status" data-testid="game-status" data-mode="ground" data-camera="first-person">
            <span class="mode-status">On foot</span><span class="status-separator" aria-hidden="true"></span><span class="camera-status">First person</span>
          </div>
        </div>
        <div class="compass glass" aria-label="Camera heading">
          <span class="compass-needle" aria-hidden="true">↑</span>
          <output class="heading-status">N 000°</output>
        </div>
        <aside class="training-status glass" aria-label="Asset and flight status">
          <strong class="cadet-status">Cadet</strong>
          <span class="rider-status">Checking cadet model</span>
          <span class="dragon-status">Checking dragon model</span>
          <span class="flight-status" hidden></span>
        </aside>
      </div>
      <p class="game-notice glass" role="status" hidden></p>
      <div class="rotate-note glass" aria-hidden="true">↻ &nbsp; Rotate for a wider field of view</div>
      <div class="touch-controls" aria-label="Touch controls">
        <button class="joystick" type="button" data-testid="touch-move" aria-label="Movement joystick"><span class="joystick-thumb" aria-hidden="true"></span></button>
        <div class="touch-actions">
          <button class="touch-action" type="button" data-input="sprint" data-testid="touch-sprint">Sprint</button>
          <button class="touch-action" type="button" data-input="jump" data-testid="touch-jump">Jump</button>
          <button class="touch-action" type="button" data-input="combat" hidden>Drill</button>
          <button class="touch-action" type="button" data-input="ascend" hidden>Rise</button>
          <button class="touch-action" type="button" data-input="descend" hidden>Land</button>
          <button class="touch-action" type="button" data-input="glide" hidden>Glide</button>
          <button class="touch-action is-gold" type="button" data-testid="touch-interact" hidden>Mount</button>
        </div>
      </div>
      <div class="play-keys glass" aria-label="Keyboard shortcuts">
        <span><kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd> Move</span>
        <span class="ground-key"><kbd>Shift</kbd> Sprint</span>
        <span><kbd>Space</kbd> <span class="space-key-label">Jump</span></span>
        <span class="combat-key" hidden><kbd>Q</kbd> Combat drill</span>
        <span class="dragon-key" hidden><kbd>E</kbd> Interact</span>
        <span class="flight-keys" hidden><kbd>R</kbd> Rise <kbd>F</kbd> Land <kbd>C</kbd> Glide</span>
        <span><span class="drag-symbol" aria-hidden="true">↔</span> Drag to look</span>
      </div>
      <div class="loading-screen" role="status" hidden><i class="ember-dot" aria-hidden="true"></i> Preparing the courtyard…</div>
    </section>

    <header class="topbar">
      <a class="brand" href="#briefing" aria-label="Emberbound field briefing">
        <span class="brand-crest" aria-hidden="true"><i></i></span>
        <span>Emberbound</span>
      </a>
      <div class="top-actions">
        <button class="quiet-button" type="button" data-testid="controls"><span class="key-icon" aria-hidden="true"></span> Controls</button>
        <button class="quiet-button" type="button" data-testid="pause" hidden><span class="pause-icon" aria-hidden="true"></span> Pause</button>
      </div>
    </header>

    <section class="briefing" id="briefing" aria-labelledby="briefing-title">
      <div class="briefing-main">
        <p class="eyebrow chapter"><span class="line" aria-hidden="true"></span> Phase 01 <span aria-hidden="true">/</span> Academy training</p>
        <h1 id="briefing-title">The Basalt<br /><em>Court</em></h1>
        <p class="description">The academy’s outer ward is open for drills. Choose a cadet and take the field.</p>
        <form class="selection-form">
          <fieldset>
            <legend>Select a cadet</legend>
            <div class="cadet-options">
              <label class="cadet-option" data-cadet="male"><input type="radio" name="cadet" value="male" checked><span class="cadet-icon" aria-hidden="true"></span><span>Male cadet</span><i class="radio-mark" aria-hidden="true"></i></label>
              <label class="cadet-option" data-cadet="female"><input type="radio" name="cadet" value="female"><span class="cadet-icon" aria-hidden="true"></span><span>Female cadet</span><i class="radio-mark" aria-hidden="true"></i></label>
            </div>
          </fieldset>
          <button type="submit" class="gold-button launch-button" data-testid="launch">Enter the courtyard <span aria-hidden="true">→</span></button>
          <p class="launch-error" role="alert" hidden></p>
        </form>
      </div>

      <aside class="briefing-objectives glass" aria-labelledby="objectives-title">
        <div class="objective-heading"><span class="diamond" aria-hidden="true">◇</span><h2 id="objectives-title">Training objectives</h2></div>
        <ul>
          <li><i class="ember-dot" aria-hidden="true"></i><span>Explore the outer ward</span><small>Open</small></li>
          <li><i class="ember-dot" aria-hidden="true"></i><span>Mount the dragon</span><small>Model required</small></li>
          <li><i class="ember-dot" aria-hidden="true"></i><span>Take off and land</span><small>Model required</small></li>
        </ul>
      </aside>
      <footer class="briefing-footer">
        <span class="build-label"><i class="ember-dot" aria-hidden="true"></i> Development build</span>
        <span class="landscape-label">Desktop &amp; mobile landscape</span>
        <span class="art-label">Courtyard concept art</span>
      </footer>
    </section>

    <dialog class="dialog-panel glass" data-testid="game-dialog" aria-labelledby="dialog-title">
      <div class="dialog-header">
        <div><p class="eyebrow dialog-kicker">Academy training</p><h2 id="dialog-title"></h2></div>
        <button class="quiet-button close-button" type="button" aria-label="Close dialog">×</button>
      </div>
      <div class="controls-content" hidden>
        <section>
          <h3>Keyboard and mouse</h3>
          <dl>
            <dt>Move</dt><dd><kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd></dd>
            <dt>Turn camera</dt><dd>Drag the courtyard view</dd>
            <dt>Sprint / jump</dt><dd><kbd>Shift</kbd> / <kbd>Space</kbd></dd>
            <dt>Combat drill with loaded cadet</dt><dd><kbd>Q</kbd></dd>
            <dt>Interact / mount / dismount</dt><dd><kbd>E</kbd></dd>
            <dt>Take off when mounted</dt><dd><kbd>Space</kbd></dd>
            <dt>Rise / descend to land / glide</dt><dd><kbd>R</kbd> / <kbd>F</kbd> / <kbd>C</kbd></dd>
          </dl>
        </section>
        <section>
          <h3>Mobile landscape</h3>
          <p>Drag the left stick to move. Drag an empty part of the courtyard view to look around. Hold the action buttons to sprint, rise, descend or glide. Tap Jump, Mount or Take off when available.</p>
        </section>
        <p class="dialog-footnote">Dragon controls become available when a local dragon model is loaded.</p>
      </div>
      <div class="pause-content" hidden>
        <button type="button" class="gold-button resume-button">Resume training <span aria-hidden="true">→</span></button>
        <button type="button" class="quiet-button return-button">Return to briefing</button>
      </div>
    </dialog>
  </main>
`
