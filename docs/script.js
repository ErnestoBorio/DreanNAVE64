/**
 * Drean NAVE 64 - Interactive Arcade Canvas & Page Controls
 * Replicates the authentic TATE (200x320) arcade feel in pure vanilla JS.
 */

document.addEventListener('DOMContentLoaded', () => {
  initArcadeSimulation();
  initScreenControls();
  initCopyButtons();
});

/* ==========================================================================
   Arcade Simulation (TATE 200x320 Canvas)
   ========================================================================== */
function initArcadeSimulation() {
  const canvas = document.getElementById('game-canvas');
  if (!canvas) return;

  const ctx = canvas.getContext('2d');
  const WIDTH = 200;
  const HEIGHT = 320;

  // Starfield Layers (scrolling down in TATE mode: 1, 2, and 4 px/frame)
  const stars = [];
  const NUM_STARS = 45;

  for (let i = 0; i < NUM_STARS; i++) {
    stars.push({
      x: Math.random() * WIDTH,
      y: Math.random() * HEIGHT,
      speed: i % 3 === 0 ? 3.5 : (i % 2 === 0 ? 2 : 1),
      size: i % 3 === 0 ? 2 : 1,
      color: i % 3 === 0 ? '#ffffff' : (i % 2 === 0 ? '#70a4b2' : '#3c4475')
    });
  }

  // Player State
  const player = {
    x: WIDTH / 2,
    y: HEIGHT - 45,
    width: 14,
    height: 18,
    targetX: WIDTH / 2,
    phase: 3,
    shotTimer: 0
  };

  // Lasers, Enemies, Particles
  const lasers = [];
  const enemies = [];
  const particles = [];

  let frameCount = 0;
  let score = 3840;

  function spawnEnemy() {
    const isSinusoidal = Math.random() > 0.4;
    enemies.push({
      x: 20 + Math.random() * (WIDTH - 40),
      y: -15,
      startX: 0,
      width: 12,
      height: 12,
      speedY: 1.2 + Math.random() * 0.8,
      sinusoidal: isSinusoidal,
      sinFreq: 0.05 + Math.random() * 0.03,
      sinAmp: 25 + Math.random() * 20,
      hp: 1
    });
    enemies[enemies.length - 1].startX = enemies[enemies.length - 1].x;
  }

  function createExplosion(x, y, count = 12) {
    for (let i = 0; i < count; i++) {
      const angle = Math.random() * Math.PI * 2;
      const speed = 0.5 + Math.random() * 2.5;
      particles.push({
        x,
        y,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        life: 1.0,
        decay: 0.03 + Math.random() * 0.04,
        color: Math.random() > 0.5 ? '#00f0ff' : '#ffb700'
      });
    }
  }

  function update() {
    frameCount++;

    // Update Stars
    for (const star of stars) {
      star.y += star.speed;
      if (star.y >= HEIGHT) {
        star.y = 0;
        star.x = Math.random() * WIDTH;
      }
    }

    // Auto-pilot player movement (sinusoidal sweep across bottom)
    player.targetX = (WIDTH / 2) + Math.sin(frameCount * 0.03) * 60;
    player.x += (player.targetX - player.x) * 0.1;

    // Player Shooting (every 8 frames)
    player.shotTimer++;
    if (player.shotTimer >= 8) {
      player.shotTimer = 0;
      // High-speed swept lasers (Phase 3: triple forward laser)
      lasers.push({ x: player.x, y: player.y - 10, vy: -12, vx: 0 });
      lasers.push({ x: player.x - 5, y: player.y - 6, vy: -11.5, vx: -0.8 });
      lasers.push({ x: player.x + 5, y: player.y - 6, vy: -11.5, vx: 0.8 });
    }

    // Update Lasers
    for (let i = lasers.length - 1; i >= 0; i--) {
      const l = lasers[i];
      l.x += l.vx;
      l.y += l.vy;
      if (l.y < 20 || l.x < 0 || l.x > WIDTH) {
        lasers.splice(i, 1);
      }
    }

    // Spawn Enemies periodically
    if (frameCount % 45 === 0 && enemies.length < 5) {
      spawnEnemy();
    }

    // Update Enemies
    for (let i = enemies.length - 1; i >= 0; i--) {
      const e = enemies[i];
      e.y += e.speedY;
      if (e.sinusoidal) {
        e.x = e.startX + Math.sin(e.y * e.sinFreq) * e.sinAmp;
      }

      // Check collision with Lasers
      for (let j = lasers.length - 1; j >= 0; j--) {
        const l = lasers[j];
        if (
          Math.abs(l.x - e.x) < (e.width / 2 + 3) &&
          Math.abs(l.y - e.y) < (e.height / 2 + 6)
        ) {
          createExplosion(e.x, e.y);
          enemies.splice(i, 1);
          lasers.splice(j, 1);
          score += 150;
          break;
        }
      }

      // Remove off-screen
      if (e.y > HEIGHT + 20) {
        enemies.splice(i, 1);
      }
    }

    // Update Particles
    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i];
      p.x += p.vx;
      p.y += p.vy;
      p.life -= p.decay;
      if (p.life <= 0) {
        particles.splice(i, 1);
      }
    }
  }

  function draw() {
    ctx.fillStyle = '#06060c';
    ctx.fillRect(0, 0, WIDTH, HEIGHT);

    // 1. Draw Starfield
    for (const star of stars) {
      ctx.fillStyle = star.color;
      ctx.fillRect(Math.floor(star.x), Math.floor(star.y), star.size, star.size);
    }

    // 2. Draw Lasers
    ctx.fillStyle = '#00f0ff';
    for (const l of lasers) {
      ctx.fillRect(Math.floor(l.x - 1), Math.floor(l.y - 8), 2, 9);
    }

    // 3. Draw Enemies (Scout Drones)
    ctx.fillStyle = '#ffb700';
    for (const e of enemies) {
      const ex = Math.floor(e.x);
      const ey = Math.floor(e.y);
      // Diamond drone silhouette
      ctx.beginPath();
      ctx.moveTo(ex, ey - 6);
      ctx.lineTo(ex + 6, ey);
      ctx.lineTo(ex, ey + 6);
      ctx.lineTo(ex - 6, ey);
      ctx.closePath();
      ctx.fill();

      // Drone Core
      ctx.fillStyle = '#ff3366';
      ctx.fillRect(ex - 1, ey - 1, 2, 2);
      ctx.fillStyle = '#ffb700';
    }

    // 4. Draw Particles
    for (const p of particles) {
      ctx.fillStyle = p.color;
      ctx.globalAlpha = Math.max(0, p.life);
      ctx.fillRect(Math.floor(p.x), Math.floor(p.y), 2, 2);
    }
    ctx.globalAlpha = 1.0;

    // 5. Draw Player Ship (Retro Vector/Pixel Fighter)
    const px = Math.floor(player.x);
    const py = Math.floor(player.y);

    // Jet Engine Thruster Flame
    ctx.fillStyle = frameCount % 2 === 0 ? '#00f0ff' : '#ffb700';
    ctx.fillRect(px - 2, py + 9, 4, 5 + (frameCount % 4));

    // Ship Wings and Cockpit (White / Light Cyan)
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.moveTo(px, py - 9);
    ctx.lineTo(px + 7, py + 8);
    ctx.lineTo(px + 3, py + 5);
    ctx.lineTo(px - 3, py + 5);
    ctx.lineTo(px - 7, py + 8);
    ctx.closePath();
    ctx.fill();

    // Twin Cannons
    ctx.fillStyle = '#70a4b2';
    ctx.fillRect(px - 6, py - 2, 2, 6);
    ctx.fillRect(px + 4, py - 2, 2, 6);

    // 6. Draw Static Top HUD Split (Line 0-14)
    ctx.fillStyle = 'rgba(7, 7, 18, 0.9)';
    ctx.fillRect(0, 0, WIDTH, 16);
    ctx.strokeStyle = 'rgba(112, 164, 178, 0.4)';
    ctx.beginPath();
    ctx.moveTo(0, 16.5);
    ctx.lineTo(WIDTH, 16.5);
    ctx.stroke();

    ctx.fillStyle = '#00f0ff';
    ctx.font = '7px monospace';
    ctx.fillText(`1UP ${score.toString().padStart(6, '0')}`, 4, 11);

    ctx.fillStyle = '#39ff14';
    ctx.fillText(`ENG:[|||||]`, 96, 11);

    ctx.fillStyle = '#ffb700';
    ctx.fillText(`P:3`, 175, 11);
  }

  let animationId;
  function loop() {
    update();
    draw();
    animationId = requestAnimationFrame(loop);
  }

  loop();
}

/* ==========================================================================
   Screen Controls (Toggle Canvas vs Title Preview & Scanlines)
   ========================================================================== */
function initScreenControls() {
  const toggleScreenBtn = document.getElementById('toggle-screen-btn');
  const toggleCrtBtn = document.getElementById('toggle-crt-btn');
  const canvas = document.getElementById('game-canvas');
  const titleImg = document.getElementById('title-preview-img');
  const scanlines = document.querySelector('.scanlines');

  let isTitleView = false;
  let scanlinesActive = true;

  if (toggleScreenBtn && canvas && titleImg) {
    toggleScreenBtn.addEventListener('click', () => {
      isTitleView = !isTitleView;
      if (isTitleView) {
        canvas.classList.add('hidden');
        titleImg.classList.remove('hidden');
        toggleScreenBtn.textContent = 'SIMULATION';
      } else {
        canvas.classList.remove('hidden');
        titleImg.classList.add('hidden');
        toggleScreenBtn.textContent = 'TITLE SCREEN';
      }
    });
  }

  if (toggleCrtBtn && scanlines) {
    toggleCrtBtn.addEventListener('click', () => {
      scanlinesActive = !scanlinesActive;
      scanlines.style.opacity = scanlinesActive ? '0.6' : '0';
      toggleCrtBtn.textContent = scanlinesActive ? 'SCANLINES' : 'CLEAN';
    });
  }
}

/* ==========================================================================
   Quickstart Code Copy Button
   ========================================================================== */
function initCopyButtons() {
  const copyBtn = document.getElementById('copy-code-btn');
  if (!copyBtn) return;

  copyBtn.addEventListener('click', async () => {
    const code = `git clone https://github.com/ErnestoBorio/DreanNAVE64.git
cd DreanNAVE64
./build.sh --all
./run_vice.sh`;

    try {
      await navigator.clipboard.writeText(code);
      const originalText = copyBtn.textContent;
      copyBtn.textContent = 'COPIED!';
      copyBtn.style.background = '#39ff14';
      copyBtn.style.color = '#000';
      setTimeout(() => {
        copyBtn.textContent = originalText;
        copyBtn.style.background = '';
        copyBtn.style.color = '';
      }, 2000);
    } catch (err) {
      console.warn('Failed to copy to clipboard', err);
    }
  });
}
