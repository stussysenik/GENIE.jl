function _narrative_target(narrative::Symbol, progress::Float64, peak::Float64)
    p = clamp01(progress)

    if narrative == :warmup
        return clamp01(0.34 + 0.56 * p^1.18)
    end

    if narrative == :journey
        return clamp01(0.55 + 0.22 * sin(2pi * (p - 0.15)) + 0.18 * p)
    end

    if p <= 0.65
        return clamp01(0.42 + (peak - 0.42) * (p / 0.65))
    end

    decay = (p - 0.65) / 0.35
    return clamp01(peak - 0.28 * decay)
end

function plan_set(
    seed_track::TrackAnalysis,
    library::Vector{TrackAnalysis};
    config::SetPlanConfig = SetPlanConfig(),
)
    if isempty(library)
        return SetPlan([seed_track], PlannedTransition[], seed_track.atoms.duration, config.narrative)
    end

    dedup = Dict{String, TrackAnalysis}()
    for track in library
        dedup[track.atoms.track_id] = track
    end
    dedup[seed_track.atoms.track_id] = seed_track

    effective_track_seconds = max(90, config.average_track_seconds - config.average_transition_seconds)
    target_count = max(2, round(Int, config.duration_minutes * 60 / effective_track_seconds))
    target_count = min(target_count, length(dedup))

    selected = TrackAnalysis[seed_track]
    transitions = PlannedTransition[]

    remaining = Dict(key => value for (key, value) in dedup if key != seed_track.atoms.track_id)

    while length(selected) < target_count && !isempty(remaining)
        progress = safe_div(length(selected), target_count - 1; default = 1.0)
        target_energy = _narrative_target(config.narrative, progress, config.target_peak)

        current = selected[end]
        best_track = nothing
        best_total = -1.0
        best_transition = nothing

        for candidate in values(remaining)
            target_lift = target_energy - current.atoms.energy_index
            base = transition_recommendation(current, candidate; target_energy_lift = target_lift)

            narrative_fit = clamp01(1.0 - abs(candidate.atoms.energy_index - target_energy))
            total_score = clamp01(0.74 * base.score + 0.26 * narrative_fit)

            if total_score > best_total
                best_total = total_score
                best_track = candidate
                best_transition = base
            end
        end

        if best_track === nothing || best_transition === nothing
            break
        end

        note = @sprintf(
            "tempo=%.2f harmonic=%.2f energy=%.2f genre=%.2f",
            best_transition.tempo_score,
            best_transition.harmonic_score,
            best_transition.energy_score,
            best_transition.genre_score,
        )

        push!(transitions, PlannedTransition(
            selected[end].atoms.track_id,
            best_track.atoms.track_id,
            best_total,
            target_energy,
            note,
        ))

        push!(selected, best_track)
        delete!(remaining, best_track.atoms.track_id)
    end

    total_runtime = sum(track -> track.atoms.duration.value, selected)
    overlap = length(transitions) * config.average_transition_seconds
    estimated_seconds = max(60.0, total_runtime - overlap)

    return SetPlan(selected, transitions, Seconds(estimated_seconds), config.narrative)
end

function plan_set_by_id(
    seed_track_id::AbstractString,
    library::Vector{TrackAnalysis};
    config::SetPlanConfig = SetPlanConfig(),
)
    for track in library
        if track.atoms.track_id == seed_track_id
            return plan_set(track, library; config = config)
        end
    end
    error("Seed track ID not found in library: $(seed_track_id)")
end
