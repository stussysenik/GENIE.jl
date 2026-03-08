# GENIE.jl

- edit: this was an attempt to use the Julia-fiest web framework and essentially code up the audio signature already

`GENIE.jl` is an audio genre intelligence + DJ engineering toolkit in Julia.
It models atomic sound-production units and uses them to drive:

- low-level feature extraction from raw PCM audio
- genre ranking with confidence scores
- harmonic + tempo-aware transition scoring
- narrative set planning for live DJ workflows

## Core Capabilities

- Atomic units: `Hz`, `BPM`, `dBFS`, `LUFS`, `Seconds`
- DSP descriptors: centroid, rolloff, transients, groove, energy bands
- Genre intelligence: techno, house, trance, drum_and_bass, hip_hop, ambient, dubstep
- DJ engine: key-wheel compatibility, tempo stretch tolerance, energy lift targeting
- Set planner: warmup / peak_time / journey narratives

## Quick Start

```bash
cd /Users/senik/Desktop/GENIE.jl
julia --project -e 'using Pkg; Pkg.instantiate()'
julia --project bin/genie.jl --help
```

## CLI

Analyze a WAV file:

```bash
julia --project bin/genie.jl analyze-wav ./audio/my_track.wav --track-id my001 --title "My Track" --artist "Unknown" --key 8A
```

Classify a library from TOML:

```bash
julia --project bin/genie.jl classify-library ./examples/library.toml --out ./tmp/classified.toml
```

Plan a set:

```bash
julia --project bin/genie.jl plan-set ./examples/library.toml --seed trk_tech_001 --minutes 90 --narrative peak_time --out ./tmp/plan.toml
```

## Data Format

Use TOML with a `[[tracks]]` array. See `examples/library.toml`.

## Category Theory + Curry-Howard

`GENIE.jl` also ships with a proof module where:

- products (`And{A,B}`) model conjunction `A ∧ B`
- coproducts (`Either{A,B}`) model disjunction `A ∨ B`
- functions model implication `A -> B`
- `Bottom` (`Union{}`) models falsehood `⊥`
- `curry`/`uncurry` model the exponential adjunction in a CCC

Example:

```julia
pair = and_intro("kick", 808)
swapped = product_commutes(pair)          # proof of A∧B -> B∧A

f = (p::And{Int, Int}) -> and_elim_left(p) - and_elim_right(p)
curried = curry(f)                        # proof term for currying
uncurried = uncurry(curried)              # inverse proof term
```

## Editorial Website

A mission-control style web console is included in `web/` with:

- dual-deck telemetry for live/current and candidate tracks
- transition optimizer matrix with score components (tempo/harmonic/energy)
- energy flight-path chart with target vs predicted trajectory
- anomaly and safety bus with risk-level signaling
- 14 parallel agent layer board with live status/latency simulation
- category-theory and Curry-Howard constraint panel

Run locally:

```bash
cd /Users/senik/Desktop/GENIE.jl
python3 -m http.server 8080
```

Then open:

```text
http://localhost:8080/web/
```

## Notes

- The WAV reader currently supports PCM16 WAV files.
- Feature extraction uses FFTW if available, with a pure-Julia fallback.
