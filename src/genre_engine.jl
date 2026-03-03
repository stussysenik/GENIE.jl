struct GenreProfile
    name::String
    bpm_center::Float64
    bpm_spread::Float64
    centroid_center::Float64
    centroid_spread::Float64
    bass_center::Float64
    high_center::Float64
    transient_center::Float64
    dance_center::Float64
    energy_center::Float64
end

const DEFAULT_GENRE_PROFILES = GenreProfile[
    GenreProfile("techno", 130.0, 8.0, 1850.0, 620.0, 0.42, 0.22, 8.5, 0.84, 0.86),
    GenreProfile("house", 124.0, 7.0, 1650.0, 560.0, 0.40, 0.21, 6.8, 0.88, 0.80),
    GenreProfile("trance", 136.0, 8.0, 2300.0, 750.0, 0.36, 0.30, 6.0, 0.83, 0.82),
    GenreProfile("drum_and_bass", 174.0, 12.0, 2550.0, 850.0, 0.39, 0.33, 10.0, 0.76, 0.90),
    GenreProfile("hip_hop", 92.0, 15.0, 1300.0, 520.0, 0.52, 0.14, 4.4, 0.67, 0.66),
    GenreProfile("ambient", 88.0, 20.0, 1450.0, 780.0, 0.30, 0.18, 2.0, 0.32, 0.32),
    GenreProfile("dubstep", 142.0, 16.0, 2150.0, 820.0, 0.51, 0.28, 8.3, 0.62, 0.87),
]

function _similarity(value::Float64, center::Float64, spread::Float64)
    z = (value - center) / max(spread, EPS64)
    return exp(-0.5 * z * z)
end

function _bpm_similarity(track_bpm::Float64, profile::GenreProfile)
    direct = _similarity(track_bpm, profile.bpm_center, profile.bpm_spread)
    half_time = _similarity(track_bpm * 0.5, profile.bpm_center, profile.bpm_spread)
    double_time = _similarity(track_bpm * 2.0, profile.bpm_center, profile.bpm_spread)
    return max(direct, half_time, double_time)
end

function _score_profile(track::TrackAtoms, profile::GenreProfile)
    bpm_score = _bpm_similarity(track.bpm.value, profile)
    centroid_score = _similarity(track.spectral_centroid.value, profile.centroid_center, profile.centroid_spread)
    bass_score = _similarity(track.bass_ratio, profile.bass_center, 0.12)
    high_score = _similarity(track.high_ratio, profile.high_center, 0.12)
    transient_score = _similarity(track.transient_density, profile.transient_center, 3.5)
    dance_score = _similarity(track.danceability, profile.dance_center, 0.18)
    energy_score = _similarity(track.energy_index, profile.energy_center, 0.17)

    return (
        0.24 * bpm_score +
        0.12 * centroid_score +
        0.14 * bass_score +
        0.08 * high_score +
        0.12 * transient_score +
        0.15 * dance_score +
        0.15 * energy_score
    )
end

function infer_genres(track::TrackAtoms; top_k::Int = 3, profiles::Vector{GenreProfile} = DEFAULT_GENRE_PROFILES)
    raw_scores = [_score_profile(track, profile) for profile in profiles]
    total = sum(raw_scores)

    if total <= EPS64
        return [GenreScore(profile.name, 0.0) for profile in profiles[1:min(top_k, length(profiles))]]
    end

    ranked = GenreScore[]
    for (idx, profile) in enumerate(profiles)
        push!(ranked, GenreScore(profile.name, raw_scores[idx] / total))
    end

    sort!(ranked, by = score -> score.confidence, rev = true)
    return ranked[1:min(top_k, length(ranked))]
end

function classify_track(track::TrackAtoms; top_k::Int = 3)
    ranking = infer_genres(track; top_k = top_k)
    primary = isempty(ranking) ? "unknown" : ranking[1].label
    return TrackAnalysis(track, ranking, primary)
end

function classify_tracks(tracks::Vector{TrackAtoms}; top_k::Int = 3)
    return [classify_track(track; top_k = top_k) for track in tracks]
end
