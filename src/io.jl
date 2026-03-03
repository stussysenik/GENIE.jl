function _read_u16(io::IO)
    bytes = read(io, 2)
    return reinterpret(UInt16, bytes)[1]
end

function _read_u32(io::IO)
    bytes = read(io, 4)
    return reinterpret(UInt32, bytes)[1]
end

function read_wav_pcm16(path::AbstractString)
    open(path, "r") do io
        riff = String(read(io, 4))
        riff == "RIFF" || error("Invalid WAV file: missing RIFF header")

        _ = _read_u32(io)

        wave = String(read(io, 4))
        wave == "WAVE" || error("Invalid WAV file: missing WAVE header")

        audio_format = 0
        channels = 0
        sample_rate = 0
        bits_per_sample = 0
        pcm_data = UInt8[]

        while !eof(io)
            chunk_id = String(read(io, 4))
            chunk_size = Int(_read_u32(io))

            if chunk_id == "fmt "
                audio_format = Int(_read_u16(io))
                channels = Int(_read_u16(io))
                sample_rate = Int(_read_u32(io))
                _ = _read_u32(io)
                _ = _read_u16(io)
                bits_per_sample = Int(_read_u16(io))

                remaining = chunk_size - 16
                if remaining > 0
                    read(io, remaining)
                end
            elseif chunk_id == "data"
                pcm_data = read(io, chunk_size)
            else
                read(io, chunk_size)
            end

            if isodd(chunk_size) && !eof(io)
                read(io, UInt8)
            end
        end

        audio_format == 1 || error("Only PCM WAV (format 1) is supported")
        bits_per_sample == 16 || error("Only 16-bit PCM WAV is currently supported")
        channels > 0 || error("Invalid WAV file: channel count")
        sample_rate > 0 || error("Invalid WAV file: sample rate")
        !isempty(pcm_data) || error("Invalid WAV file: data chunk missing")

        int_samples = reinterpret(Int16, pcm_data)
        frame_count = div(length(int_samples), channels)
        mono = Vector{Float64}(undef, frame_count)

        scale = 32768.0
        for frame in 1:frame_count
            acc = 0.0
            base = (frame - 1) * channels
            for channel in 1:channels
                acc += int_samples[base + channel]
            end
            mono[frame] = (acc / channels) / scale
        end

        return mono, sample_rate
    end
end

function analyze_wav_file(
    path::AbstractString;
    track_id::AbstractString = splitext(basename(path))[1],
    title::AbstractString = splitext(basename(path))[1],
    artist::AbstractString = "Unknown Artist",
    musical_key::AbstractString = "Unknown",
    config::AnalyzerConfig = AnalyzerConfig(),
)
    signal, sample_rate = read_wav_pcm16(path)
    atoms = extract_atoms(
        signal,
        sample_rate;
        track_id = track_id,
        title = title,
        artist = artist,
        musical_key = musical_key,
        config = config,
    )
    return classify_track(atoms)
end

_as_string(value, default::String) = value === nothing ? default : String(value)
_as_float(value, default::Float64) = value === nothing ? default : Float64(value)

function _track_from_toml(raw::AbstractDict{String, Any})
    return TrackAtoms(
        track_id = _as_string(get(raw, "track_id", nothing), "unknown_track"),
        title = _as_string(get(raw, "title", nothing), "Unknown Title"),
        artist = _as_string(get(raw, "artist", nothing), "Unknown Artist"),
        duration_seconds = _as_float(get(raw, "duration_seconds", nothing), 300.0),
        musical_key = _as_string(get(raw, "musical_key", nothing), "Unknown"),
        bpm = _as_float(get(raw, "bpm", nothing), 120.0),
        rms_dbfs = _as_float(get(raw, "rms_dbfs", nothing), -14.0),
        loudness_lufs = _as_float(get(raw, "loudness_lufs", nothing), -11.0),
        crest_factor_db = _as_float(get(raw, "crest_factor_db", nothing), 9.0),
        spectral_centroid_hz = _as_float(get(raw, "spectral_centroid_hz", nothing), 1500.0),
        spectral_rolloff_hz = _as_float(get(raw, "spectral_rolloff_hz", nothing), 5200.0),
        transient_density = _as_float(get(raw, "transient_density", nothing), 5.5),
        bass_ratio = _as_float(get(raw, "bass_ratio", nothing), 0.35),
        high_ratio = _as_float(get(raw, "high_ratio", nothing), 0.25),
        rhythmic_stability = _as_float(get(raw, "rhythmic_stability", nothing), 0.70),
        swing_ratio = _as_float(get(raw, "swing_ratio", nothing), 1.0),
        energy_index = _as_float(get(raw, "energy_index", nothing), 0.60),
        danceability = _as_float(get(raw, "danceability", nothing), 0.72),
    )
end

function load_library_toml(path::AbstractString)
    parsed = TOML.parsefile(path)
    haskey(parsed, "tracks") || error("Library TOML must define [[tracks]]")

    raw_tracks = parsed["tracks"]
    raw_tracks isa AbstractVector || error("Library TOML tracks must be an array")

    analyses = TrackAnalysis[]
    for item in raw_tracks
        item isa AbstractDict{String, Any} || error("Each track entry must be a table")
        atoms = _track_from_toml(item)
        push!(analyses, classify_track(atoms))
    end

    return analyses
end

function _genre_rank_to_dict(rank::Vector{GenreScore})
    out = Vector{Dict{String, Any}}()
    for score in rank
        push!(out, Dict(
            "label" => score.label,
            "confidence" => round(score.confidence, digits = 5),
        ))
    end
    return out
end

function _analysis_to_dict(analysis::TrackAnalysis)
    atoms = analysis.atoms

    return Dict(
        "track_id" => atoms.track_id,
        "title" => atoms.title,
        "artist" => atoms.artist,
        "duration_seconds" => round(atoms.duration.value, digits = 3),
        "musical_key" => atoms.musical_key,
        "bpm" => round(atoms.bpm.value, digits = 4),
        "rms_dbfs" => round(atoms.rms_dbfs.value, digits = 4),
        "loudness_lufs" => round(atoms.loudness_lufs.value, digits = 4),
        "crest_factor_db" => round(atoms.crest_factor_db, digits = 4),
        "spectral_centroid_hz" => round(atoms.spectral_centroid.value, digits = 4),
        "spectral_rolloff_hz" => round(atoms.spectral_rolloff.value, digits = 4),
        "transient_density" => round(atoms.transient_density, digits = 5),
        "bass_ratio" => round(atoms.bass_ratio, digits = 5),
        "high_ratio" => round(atoms.high_ratio, digits = 5),
        "rhythmic_stability" => round(atoms.rhythmic_stability, digits = 5),
        "swing_ratio" => round(atoms.swing_ratio, digits = 5),
        "energy_index" => round(atoms.energy_index, digits = 5),
        "danceability" => round(atoms.danceability, digits = 5),
        "primary_genre" => analysis.primary_genre,
        "genre_rank" => _genre_rank_to_dict(analysis.genre_rank),
    )
end

function save_analyses_toml(path::AbstractString, analyses::Vector{TrackAnalysis})
    payload = Dict(
        "generated_at" => string(Dates.now()),
        "tracks" => [_analysis_to_dict(analysis) for analysis in analyses],
    )

    open(path, "w") do io
        TOML.print(io, payload)
    end

    return path
end

function _transition_to_dict(transition::PlannedTransition)
    return Dict(
        "from_track_id" => transition.from_track_id,
        "to_track_id" => transition.to_track_id,
        "score" => round(transition.score, digits = 5),
        "target_energy" => round(transition.target_energy, digits = 5),
        "note" => transition.note,
    )
end

function save_set_plan_toml(path::AbstractString, plan::SetPlan)
    payload = Dict(
        "generated_at" => string(Dates.now()),
        "narrative" => String(plan.narrative),
        "estimated_duration_seconds" => round(plan.estimated_duration.value, digits = 3),
        "tracks" => [_analysis_to_dict(track) for track in plan.tracks],
        "transitions" => [_transition_to_dict(transition) for transition in plan.transitions],
    )

    open(path, "w") do io
        TOML.print(io, payload)
    end

    return path
end

function track_report(analysis::TrackAnalysis)
    a = analysis.atoms
    genres = join([@sprintf("%s=%.3f", g.label, g.confidence) for g in analysis.genre_rank], ", ")

    return join([
        @sprintf("Track: %s - %s", a.artist, a.title),
        @sprintf("ID: %s", a.track_id),
        @sprintf("Tempo/Key: %.2f BPM | %s", a.bpm.value, a.musical_key),
        @sprintf("Energy/Danceability: %.3f / %.3f", a.energy_index, a.danceability),
        @sprintf("Centroid/Rolloff: %.1f Hz / %.1f Hz", a.spectral_centroid.value, a.spectral_rolloff.value),
        @sprintf("Primary Genre: %s", analysis.primary_genre),
        @sprintf("Genre Confidence: %s", genres),
    ], "\n")
end

function plan_report(plan::SetPlan)
    lines = String[]
    push!(lines, @sprintf("Narrative: %s", String(plan.narrative)))
    push!(lines, @sprintf("Estimated Duration: %.1f minutes", plan.estimated_duration.value / 60.0))
    push!(lines, @sprintf("Tracks: %d", length(plan.tracks)))

    for (idx, track) in enumerate(plan.tracks)
        push!(lines, @sprintf(
            "%02d. %s - %s | %.1f BPM | %s | E=%.3f | %s",
            idx,
            track.atoms.artist,
            track.atoms.title,
            track.atoms.bpm.value,
            track.atoms.musical_key,
            track.atoms.energy_index,
            track.primary_genre,
        ))
    end

    if !isempty(plan.transitions)
        push!(lines, "Transitions:")
        for transition in plan.transitions
            push!(lines, @sprintf(
                "%s -> %s | score=%.3f | target_energy=%.3f | %s",
                transition.from_track_id,
                transition.to_track_id,
                transition.score,
                transition.target_energy,
                transition.note,
            ))
        end
    end

    return join(lines, "\n")
end
