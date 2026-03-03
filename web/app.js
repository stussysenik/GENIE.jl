const library = [
  { id: "trk_tech_001", title: "Iron Pulse", artist: "Factory Unit", bpm: 129.8, key: "8A", energy: 0.88, lufs: -7.8, genre: "techno", dance: 0.86 },
  { id: "trk_house_001", title: "Late Platform", artist: "Metro Loop", bpm: 124.7, key: "9A", energy: 0.79, lufs: -8.5, genre: "house", dance: 0.91 },
  { id: "trk_trance_001", title: "Neon Horizon", artist: "Arc Relay", bpm: 137.2, key: "10A", energy: 0.83, lufs: -8.9, genre: "trance", dance: 0.82 },
  { id: "trk_dnb_001", title: "Vector Break", artist: "Pulse Engine", bpm: 173.5, key: "11A", energy: 0.92, lufs: -6.9, genre: "drum_and_bass", dance: 0.74 },
  { id: "trk_hiphop_001", title: "Concrete Swing", artist: "Block Scholar", bpm: 94.0, key: "4A", energy: 0.66, lufs: -10.2, genre: "hip_hop", dance: 0.69 },
  { id: "trk_ambient_001", title: "Polar Air", artist: "Signal Garden", bpm: 82.0, key: "7B", energy: 0.28, lufs: -17.7, genre: "ambient", dance: 0.31 },
  { id: "trk_dub_001", title: "Sub Pressure", artist: "Low-End Bureau", bpm: 143.0, key: "2A", energy: 0.88, lufs: -7.2, genre: "dubstep", dance: 0.66 },
  { id: "trk_house_002", title: "Sunrise Utility", artist: "Metro Loop", bpm: 122.5, key: "8A", energy: 0.73, lufs: -9.0, genre: "house", dance: 0.88 },
  { id: "trk_tech_003", title: "Magnet Rail", artist: "Factory Unit", bpm: 131.4, key: "7A", energy: 0.86, lufs: -8.1, genre: "techno", dance: 0.84 },
  { id: "trk_trance_002", title: "Ion Halo", artist: "Arc Relay", bpm: 134.5, key: "11A", energy: 0.80, lufs: -9.3, genre: "trance", dance: 0.78 },
  { id: "trk_breaks_001", title: "Orbit Cut", artist: "Vanta Crew", bpm: 130.1, key: "8B", energy: 0.77, lufs: -8.8, genre: "breaks", dance: 0.80 },
  { id: "trk_tech_004", title: "Thermal Gate", artist: "Foundry Mode", bpm: 128.6, key: "9A", energy: 0.82, lufs: -8.4, genre: "techno", dance: 0.85 },
];

const agentLayers = [
  { id: 1, name: "Input Acquisition", domain: "signal", morphism: "MicSignal -> SampleStream", proof: "Top -> And{Hz,dBFS}", latency: 3 },
  { id: 2, name: "Signal Conditioning", domain: "signal", morphism: "SampleStream -> NormalizedStream", proof: "A -> A", latency: 5 },
  { id: 3, name: "Frame Scheduler", domain: "signal", morphism: "NormalizedStream -> FrameSet", proof: "A -> And{Frame,Frame}", latency: 7 },
  { id: 4, name: "Spectral Lift", domain: "signal", morphism: "FrameSet -> SpectrumSet", proof: "Frame -> Either{C,R}", latency: 9 },
  { id: 5, name: "Atom Inference", domain: "semantic", morphism: "SpectrumSet -> TrackAtoms", proof: "And{Hz,BPM} -> TrackAtoms", latency: 8 },
  { id: 6, name: "Rhythm Detector", domain: "semantic", morphism: "TrackAtoms -> RhythmState", proof: "A -> Not{Not{A}}", latency: 11 },
  { id: 7, name: "Genre Posterior", domain: "semantic", morphism: "RhythmState -> GenreVector", proof: "And{A,B} -> B", latency: 13 },
  { id: 8, name: "Uncertainty Gate", domain: "semantic", morphism: "GenreVector -> RankedGenres", proof: "Either{A,B} -> A|B", latency: 10 },
  { id: 9, name: "Harmonic Router", domain: "mixing", morphism: "RankedGenres -> HarmonicState", proof: "A -> (B -> And{A,B})", latency: 14 },
  { id: 10, name: "Tempo Controller", domain: "mixing", morphism: "HarmonicState -> TempoState", proof: "And{A,B} -> A", latency: 9 },
  { id: 11, name: "Energy Controller", domain: "mixing", morphism: "TempoState -> TransitionGraph", proof: "A -> (B -> C)", latency: 12 },
  { id: 12, name: "Transition Solver", domain: "planning", morphism: "TransitionGraph -> SetPlan", proof: "(A x B -> C) ~= (A -> B -> C)", latency: 17 },
  { id: 13, name: "Narrative Planner", domain: "planning", morphism: "SetPlan -> Report", proof: "A, (A->B) |- B", latency: 8 },
  { id: 14, name: "Operator Surface", domain: "ops", morphism: "Report -> DecisionSurface", proof: "Bottom -> T", latency: 4 },
];

const genreFamily = {
  techno: "four_on_floor",
  house: "four_on_floor",
  trance: "euphoric",
  drum_and_bass: "breaks",
  breaks: "breaks",
  hip_hop: "breaks",
  dubstep: "bass",
  ambient: "atmospheric",
};

const state = {
  startMs: Date.now(),
  tick: 0,
  currentA: library[0],
  currentB: library[1],
  recommendations: [],
  phaseA: 0.24,
  phaseB: 0.66,
  targetLift: 0.05,
};

function clamp(value, low = 0, high = 1) {
  return Math.max(low, Math.min(high, value));
}

function formatClock(seconds) {
  const h = Math.floor(seconds / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  const s = seconds % 60;
  return `T+${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
}

function parseCamelot(key) {
  const m = String(key).trim().toUpperCase().match(/^(\d{1,2})([AB])$/);
  if (!m) return null;
  return { num: Number(m[1]), letter: m[2] };
}

function circularDistance(a, b, modulo) {
  const d = Math.abs(a - b);
  return Math.min(d, modulo - d);
}

function harmonicCompatibility(keyA, keyB) {
  const a = parseCamelot(keyA);
  const b = parseCamelot(keyB);
  if (!a || !b) return 0.35;

  if (a.num === b.num && a.letter === b.letter) return 1.0;
  if (a.num === b.num && a.letter !== b.letter) return 0.92;

  const ring = circularDistance(a.num, b.num, 12);
  if (ring === 1 && a.letter === b.letter) return 0.86;
  if (ring === 1 && a.letter !== b.letter) return 0.72;
  if (ring === 6 && a.letter === b.letter) return 0.64;
  return 0.25;
}

function tempoCompatibility(bpmA, bpmB, maxShift = 8) {
  const shift = Math.abs(bpmB - bpmA);
  return clamp(1 - shift / maxShift);
}

function genreCompatibility(genreA, genreB) {
  if (genreA === genreB) return 1;
  const famA = genreFamily[genreA] || "";
  const famB = genreFamily[genreB] || "";
  if (famA && famA === famB) return 0.75;
  return 0.4;
}

function energyCompatibility(currentEnergy, candidateEnergy, targetLift) {
  const actualLift = candidateEnergy - currentEnergy;
  return clamp(1 - Math.abs(actualLift - targetLift) / 0.45);
}

function scoreTransition(current, candidate, targetLift = 0.05) {
  const harmonic = harmonicCompatibility(current.key, candidate.key);
  const tempo = tempoCompatibility(current.bpm, candidate.bpm);
  const energy = energyCompatibility(current.energy, candidate.energy, targetLift);
  const genre = genreCompatibility(current.genre, candidate.genre);

  const total = clamp(0.34 * harmonic + 0.31 * tempo + 0.22 * energy + 0.13 * genre);
  const shift = ((candidate.bpm - current.bpm) / current.bpm) * 100;

  return {
    track: candidate,
    total,
    harmonic,
    tempo,
    energy,
    genre,
    shift,
  };
}

function buildRecommendations() {
  state.recommendations = library
    .filter((track) => track.id !== state.currentA.id)
    .map((track) => scoreTransition(state.currentA, track, state.targetLift))
    .sort((a, b) => b.total - a.total);
}

function chooseDeckB() {
  const top = state.recommendations.slice(0, 4);
  if (!top.length) return;

  const offset = state.tick % top.length;
  state.currentB = top[offset].track;
}

function renderDeck(prefix, track, extra) {
  document.getElementById(`${prefix}-title`).textContent = `${track.title}`;
  document.getElementById(`${prefix}-meta`).textContent = `${track.artist} | ${track.genre.replaceAll("_", " ")}`;
  document.getElementById(`${prefix}-bpm`).textContent = track.bpm.toFixed(1);
  document.getElementById(`${prefix}-key`).textContent = track.key;
  document.getElementById(`${prefix}-lufs`).textContent = `${track.lufs.toFixed(1)} LUFS`;
  document.getElementById(`${prefix}-energy`).textContent = track.energy.toFixed(3);

  if (prefix === "deck-a") {
    setBar("deck-a-energy-bar", track.energy);
    setBar("deck-a-phase-bar", extra.phase);
    setBar("deck-a-headroom-bar", clamp((-6 - track.lufs) / 12));
  } else {
    setBar("deck-b-tempo-bar", extra.tempo);
    setBar("deck-b-harmonic-bar", extra.harmonic);
    setBar("deck-b-energyfit-bar", extra.energy);
  }
}

function setBar(id, ratio) {
  const node = document.getElementById(id);
  if (!node) return;
  node.style.width = `${Math.round(clamp(ratio) * 100)}%`;
}

function renderMatrix() {
  const body = document.getElementById("matrix-body");
  if (!body) return;

  const rows = state.recommendations.slice(0, 8).map((rec) => {
    const shift = `${rec.shift >= 0 ? "+" : ""}${rec.shift.toFixed(2)}%`;
    return `<tr data-track-id="${rec.track.id}">
      <td>${rec.track.title}</td>
      <td>${shift}</td>
      <td>${rec.harmonic.toFixed(3)}</td>
      <td>${rec.energy.toFixed(3)}</td>
      <td class="score-cell">${rec.total.toFixed(3)}</td>
    </tr>`;
  });

  body.innerHTML = rows.join("");

  Array.from(body.querySelectorAll("tr")).forEach((row) => {
    row.addEventListener("click", () => {
      const id = row.dataset.trackId;
      const found = state.recommendations.find((x) => x.track.id === id);
      if (found) {
        state.currentB = found.track;
        renderAll();
      }
    });
  });
}

function trajectoryTarget(p) {
  if (p <= 0.62) return clamp(0.4 + (0.9 - 0.4) * (p / 0.62));
  return clamp(0.9 - 0.25 * ((p - 0.62) / 0.38));
}

function toSvgPoints(values, width, height, pad = 18) {
  const xSpan = width - pad * 2;
  const ySpan = height - pad * 2;

  return values
    .map((value, idx) => {
      const x = pad + (idx / (values.length - 1)) * xSpan;
      const y = pad + (1 - clamp(value)) * ySpan;
      return `${x.toFixed(2)},${y.toFixed(2)}`;
    })
    .join(" ");
}

function renderTrajectory() {
  const steps = 24;
  const target = [];
  const actual = [];

  for (let i = 0; i < steps; i += 1) {
    const p = i / (steps - 1);
    const targetValue = trajectoryTarget(p);
    const base = 0.5 * state.currentA.energy + 0.5 * state.currentB.energy;
    const drift = (Math.sin((state.tick + i) / 3) + Math.cos((state.tick + i) / 5)) * 0.03;
    const trend = (i / steps) * 0.05;

    target.push(targetValue);
    actual.push(clamp(base * 0.9 + trend + drift + targetValue * 0.12));
  }

  const width = 860;
  const height = 240;

  const targetNode = document.getElementById("trajectory-target");
  const actualNode = document.getElementById("trajectory-actual");
  const grid = document.getElementById("trajectory-grid");

  if (targetNode) targetNode.setAttribute("points", toSvgPoints(target, width, height));
  if (actualNode) actualNode.setAttribute("points", toSvgPoints(actual, width, height));

  if (grid) {
    const gridLines = [];
    for (let y = 0; y <= 4; y += 1) {
      const yy = 20 + y * 50;
      gridLines.push(`<line x1="16" y1="${yy}" x2="844" y2="${yy}"></line>`);
    }
    for (let x = 0; x <= 6; x += 1) {
      const xx = 20 + x * 136;
      gridLines.push(`<line x1="${xx}" y1="20" x2="${xx}" y2="220"></line>`);
    }
    grid.innerHTML = gridLines.join("");
  }
}

function buildAlerts(primaryRec) {
  const alerts = [];

  if (primaryRec.total < 0.62) {
    alerts.push({ level: "critical", message: "Transition confidence below mission threshold", meta: `score=${primaryRec.total.toFixed(3)}` });
  }
  if (primaryRec.tempo < 0.45) {
    alerts.push({ level: "critical", message: "Tempo warping exceeds policy envelope", meta: `shift=${primaryRec.shift.toFixed(2)}%` });
  }
  if (primaryRec.harmonic < 0.55) {
    alerts.push({ level: "warn", message: "Harmonic mismatch risk rising", meta: `compatibility=${primaryRec.harmonic.toFixed(3)}` });
  }

  const lufsDelta = Math.abs(state.currentB.lufs - state.currentA.lufs);
  if (lufsDelta > 2.6) {
    alerts.push({ level: "warn", message: "Loudness delta requires gain staging", meta: `delta=${lufsDelta.toFixed(2)} LUFS` });
  }

  if (Math.abs(state.currentB.energy - state.currentA.energy) > 0.3) {
    alerts.push({ level: "warn", message: "Energy jump may break narrative continuity", meta: `jump=${Math.abs(state.currentB.energy - state.currentA.energy).toFixed(3)}` });
  }

  if (!alerts.length) {
    alerts.push({ level: "nominal", message: "No active anomalies. Transition corridor stable.", meta: "all constraints nominal" });
    alerts.push({ level: "nominal", message: "Phase-lock error within acceptable tolerance.", meta: `phase=${Math.abs(state.phaseA - state.phaseB).toFixed(3)}` });
  }

  return alerts.slice(0, 5);
}

function renderAlerts(alerts) {
  const list = document.getElementById("alert-list");
  if (!list) return;

  list.innerHTML = alerts
    .map((alert) => `<li class="alert-item ${alert.level}"><p>${alert.message}</p><p class="alert-meta">${alert.meta}</p></li>`)
    .join("");
}

function renderAgents() {
  const grid = document.getElementById("agent-grid");
  if (!grid) return;

  const cards = agentLayers.map((agent) => {
    const jitter = Math.floor((Math.sin((state.tick + agent.id) / 2) + 1) * 4);
    const latency = agent.latency + jitter;
    const status = latency > 18 ? "critical" : latency > 13 ? "warn" : "nominal";

    return `<article class="agent-card">
      <div class="agent-top">
        <p class="agent-id">L${agent.id} / ${agent.domain}</p>
        <p class="agent-state ${status}">${status}</p>
      </div>
      <p class="agent-name">${agent.name}</p>
      <p class="agent-meta">${agent.morphism} | ${latency}ms</p>
      <p class="agent-proof">${agent.proof}</p>
    </article>`;
  });

  grid.innerHTML = cards.join("");
}

function renderMission(primaryRec, alerts) {
  const elapsed = Math.floor((Date.now() - state.startMs) / 1000);
  const missionTime = document.getElementById("mission-time");
  const missionScore = document.getElementById("mission-score");
  const missionRisk = document.getElementById("mission-risk");
  const footer = document.getElementById("footer-state");

  if (missionTime) missionTime.textContent = formatClock(elapsed);
  if (missionScore) missionScore.textContent = primaryRec.total.toFixed(3);

  const hasCritical = alerts.some((a) => a.level === "critical");
  const hasWarn = alerts.some((a) => a.level === "warn");

  const riskText = hasCritical ? "ELEVATED" : hasWarn ? "GUARDED" : "LOW";
  if (missionRisk) missionRisk.textContent = riskText;
  if (footer) footer.textContent = hasCritical ? "Constraint breach mitigation engaged" : "Control link stable";
}

function renderAll() {
  buildRecommendations();

  const primary = state.recommendations.find((r) => r.track.id === state.currentB.id) || state.recommendations[0];
  if (!primary) return;

  renderDeck("deck-a", state.currentA, { phase: state.phaseA });
  renderDeck("deck-b", state.currentB, {
    tempo: primary.tempo,
    harmonic: primary.harmonic,
    energy: primary.energy,
  });

  renderMatrix();
  renderTrajectory();

  const alerts = buildAlerts(primary);
  renderAlerts(alerts);
  renderAgents();
  renderMission(primary, alerts);
}

function tick() {
  state.tick += 1;
  state.phaseA = clamp((Math.sin(state.tick / 5) + 1) / 2);
  state.phaseB = clamp((Math.cos(state.tick / 6) + 1) / 2);

  if (state.tick % 9 === 0) {
    state.currentA = state.currentB;
    buildRecommendations();
    chooseDeckB();
  }

  renderAll();
}

function activateRevealObserver() {
  const revealables = document.querySelectorAll(".reveal:not(.in-view)");
  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add("in-view");
          observer.unobserve(entry.target);
        }
      });
    },
    { threshold: 0.12, rootMargin: "0px 0px -20px 0px" },
  );

  revealables.forEach((node) => observer.observe(node));
}

document.addEventListener("DOMContentLoaded", () => {
  buildRecommendations();
  chooseDeckB();
  renderAll();
  activateRevealObserver();
  window.setInterval(tick, 1000);
});
