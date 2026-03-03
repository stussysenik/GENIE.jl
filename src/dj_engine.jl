const KEY_TO_CAMELOT = Dict(
    "ABM" => "1A", "G#M" => "1A", "GSHARPM" => "1A",
    "EBM" => "2A", "D#M" => "2A", "DSHARPM" => "2A",
    "BBM" => "3A", "A#M" => "3A", "ASHARPM" => "3A",
    "FM" => "4A",
    "CM" => "5A",
    "GM" => "6A",
    "DM" => "7A",
    "AM" => "8A",
    "EM" => "9A",
    "BM" => "10A",
    "F#M" => "11A", "GBM" => "11A",
    "C#M" => "12A", "DBM" => "12A",

    "B" => "1B",
    "F#" => "2B", "GB" => "2B",
    "DB" => "3B", "C#" => "3B",
    "AB" => "4B", "G#" => "4B",
    "EB" => "5B", "D#" => "5B",
    "BB" => "6B", "A#" => "6B",
    "F" => "7B",
    "C" => "8B",
    "G" => "9B",
    "D" => "10B",
    "A" => "11B",
    "E" => "12B",
)

const GENRE_FAMILY = Dict(
    "techno" => "four_on_floor",
    "house" => "four_on_floor",
    "trance" => "euphoric",
    "drum_and_bass" => "breaks",
    "hip_hop" => "breaks",
    "ambient" => "atmospheric",
    "dubstep" => "bass_music",
)

function _clean_key(key::AbstractString)
    normalized = uppercase(strip(String(key)))
    normalized = replace(normalized, "♯" => "#", "♭" => "B", " " => "")
    normalized = replace(normalized, "MINOR" => "M", "MAJOR" => "")
    return normalized
end

function key_to_camelot(key::AbstractString)
    cleaned = _clean_key(key)

    camelot_match = match(r"^([1-9]|1[0-2])([AB])$", cleaned)
    if camelot_match !== nothing
        return "$(camelot_match.captures[1])$(camelot_match.captures[2])"
    end

    if haskey(KEY_TO_CAMELOT, cleaned)
        return KEY_TO_CAMELOT[cleaned]
    end

    return ""
end

function _camelot_parts(key::AbstractString)
    mapped = key_to_camelot(key)
    token = match(r"^([1-9]|1[0-2])([AB])$", mapped)
    if token === nothing
        return 0, 'X'
    end
    return parse(Int, token.captures[1]), token.captures[2][1]
end

function _neighbor_numbers(value::Int)
    left = value == 1 ? 12 : value - 1
    right = value == 12 ? 1 : value + 1
    return left, right
end

function harmonic_compatibility(a::AbstractString, b::AbstractString)
    number_a, letter_a = _camelot_parts(a)
    number_b, letter_b = _camelot_parts(b)

    if number_a == 0 || number_b == 0
        return 0.40
    end

    if number_a == number_b && letter_a == letter_b
        return 1.00
    end

    if number_a == number_b && letter_a != letter_b
        return 0.92
    end

    left, right = _neighbor_numbers(number_a)
    if (number_b == left || number_b == right) && letter_a == letter_b
        return 0.86
    end

    if (number_b == left || number_b == right) && letter_a != letter_b
        return 0.72
    end

    opposite = ((number_a + 5) % 12) + 1
    if number_b == opposite && letter_a == letter_b
        return 0.68
    end

    return 0.25
end

function tempo_compatibility(a::BPM, b::BPM; max_shift_percent::Float64 = 8.0)
    baseline = max(a.value, EPS64)
    shift = abs(b.value - a.value) / baseline * 100.0
    return clamp01(1.0 - shift / max_shift_percent)
end

function _genre_adjacency_score(current::AbstractString, candidate::AbstractString)
    a = String(current)
    b = String(candidate)

    if a == b
        return 1.0
    end

    family_a = get(GENRE_FAMILY, a, "")
    family_b = get(GENRE_FAMILY, b, "")
    if !isempty(family_a) && family_a == family_b
        return 0.74
    end

    if (a == "techno" && b == "trance") || (a == "trance" && b == "techno")
        return 0.62
    end

    if (a == "dubstep" && b == "drum_and_bass") || (a == "drum_and_bass" && b == "dubstep")
        return 0.64
    end

    if (a == "ambient" && b == "house") || (a == "house" && b == "ambient")
        return 0.58
    end

    return 0.32
end

function transition_recommendation(
    current::TrackAnalysis,
    candidate::TrackAnalysis;
    target_energy_lift::Float64 = 0.05,
)
    tempo_score = tempo_compatibility(current.atoms.bpm, candidate.atoms.bpm)
    harmonic_score = harmonic_compatibility(current.atoms.musical_key, candidate.atoms.musical_key)

    actual_lift = candidate.atoms.energy_index - current.atoms.energy_index
    energy_score = clamp01(1.0 - abs(actual_lift - target_energy_lift) / 0.45)

    genre_score = _genre_adjacency_score(current.primary_genre, candidate.primary_genre)

    total_score = clamp01(
        0.31 * tempo_score +
        0.34 * harmonic_score +
        0.22 * energy_score +
        0.13 * genre_score,
    )

    return TransitionRecommendation(candidate, total_score, tempo_score, harmonic_score, energy_score, genre_score)
end

function suggest_next_tracks(
    current::TrackAnalysis,
    candidates::Vector{TrackAnalysis};
    top_n::Int = 5,
    target_energy_lift::Float64 = 0.05,
)
    scored = TransitionRecommendation[]
    for candidate in candidates
        if candidate.atoms.track_id == current.atoms.track_id
            continue
        end
        push!(scored, transition_recommendation(current, candidate; target_energy_lift = target_energy_lift))
    end

    sort!(scored, by = recommendation -> recommendation.score, rev = true)
    return scored[1:min(top_n, length(scored))]
end
