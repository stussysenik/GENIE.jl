struct TrackAtoms
    track_id::String
    title::String
    artist::String
    duration::Seconds
    musical_key::String
    bpm::BPM
    rms_dbfs::DecibelFS
    loudness_lufs::LUFS
    crest_factor_db::Float64
    spectral_centroid::Hertz
    spectral_rolloff::Hertz
    transient_density::Float64
    bass_ratio::Float64
    high_ratio::Float64
    rhythmic_stability::Float64
    swing_ratio::Float64
    energy_index::Float64
    danceability::Float64
end

function TrackAtoms(; 
    track_id::AbstractString,
    title::AbstractString = "Unknown Title",
    artist::AbstractString = "Unknown Artist",
    duration_seconds::Real = 300.0,
    musical_key::AbstractString = "Unknown",
    bpm::Real = 120.0,
    rms_dbfs::Real = -14.0,
    loudness_lufs::Real = -11.0,
    crest_factor_db::Real = 9.0,
    spectral_centroid_hz::Real = 1500.0,
    spectral_rolloff_hz::Real = 5200.0,
    transient_density::Real = 5.5,
    bass_ratio::Real = 0.35,
    high_ratio::Real = 0.25,
    rhythmic_stability::Real = 0.70,
    swing_ratio::Real = 1.0,
    energy_index::Real = 0.60,
    danceability::Real = 0.72
)
    return TrackAtoms(
        String(track_id),
        String(title),
        String(artist),
        Seconds(duration_seconds),
        String(musical_key),
        BPM(bpm),
        DecibelFS(rms_dbfs),
        LUFS(loudness_lufs),
        Float64(crest_factor_db),
        Hertz(spectral_centroid_hz),
        Hertz(spectral_rolloff_hz),
        max(0.0, Float64(transient_density)),
        clamp01(bass_ratio),
        clamp01(high_ratio),
        clamp01(rhythmic_stability),
        clamp(Float64(swing_ratio), 0.5, 1.5),
        clamp01(energy_index),
        clamp01(danceability),
    )
end

struct GenreScore
    label::String
    confidence::Float64
end

GenreScore(label::AbstractString, confidence::Real) = GenreScore(String(label), clamp01(confidence))

struct TrackAnalysis
    atoms::TrackAtoms
    genre_rank::Vector{GenreScore}
    primary_genre::String
end

struct TransitionRecommendation
    track::TrackAnalysis
    score::Float64
    tempo_score::Float64
    harmonic_score::Float64
    energy_score::Float64
    genre_score::Float64
end

struct SetPlanConfig
    duration_minutes::Int
    average_track_seconds::Int
    average_transition_seconds::Int
    narrative::Symbol
    target_peak::Float64
end

function SetPlanConfig(; 
    duration_minutes::Int = 90,
    average_track_seconds::Int = 360,
    average_transition_seconds::Int = 24,
    narrative::Symbol = :peak_time,
    target_peak::Float64 = 0.88
)
    return SetPlanConfig(
        duration_minutes,
        average_track_seconds,
        average_transition_seconds,
        narrative,
        clamp01(target_peak),
    )
end

struct PlannedTransition
    from_track_id::String
    to_track_id::String
    score::Float64
    target_energy::Float64
    note::String
end

struct SetPlan
    tracks::Vector{TrackAnalysis}
    transitions::Vector{PlannedTransition}
    estimated_duration::Seconds
    narrative::Symbol
end
