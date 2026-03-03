struct AnalyzerConfig
    frame_size::Int
    hop_size::Int
    min_bpm::Float64
    max_bpm::Float64
end

AnalyzerConfig(; frame_size::Int = 2048, hop_size::Int = 512, min_bpm::Float64 = 70.0, max_bpm::Float64 = 180.0) =
    AnalyzerConfig(frame_size, hop_size, min_bpm, max_bpm)

const HAS_FFTW = let ok = false
    try
        @eval import FFTW
        ok = true
    catch
        ok = false
    end
    ok
end

function _normalize_audio(signal::Vector{Float64})
    peak = maximum(abs.(signal))
    if peak <= EPS64
        return signal
    end
    if peak > 1.0
        return signal ./ peak
    end
    return signal
end

function _hann_window(size::Int)
    if size <= 1
        return ones(Float64, size)
    end
    return 0.5 .- 0.5 .* cos.(2pi .* (0:(size - 1)) ./ (size - 1))
end

function _frames(signal::Vector{Float64}, frame_size::Int, hop_size::Int)
    n = length(signal)
    if n <= frame_size
        frame = zeros(Float64, frame_size)
        frame[1:n] .= signal
        return [frame]
    end

    frames = Vector{Vector{Float64}}()
    start_idx = 1
    while start_idx <= n
        stop_idx = min(start_idx + frame_size - 1, n)
        frame = zeros(Float64, frame_size)
        frame[1:(stop_idx - start_idx + 1)] .= @view signal[start_idx:stop_idx]
        push!(frames, frame)
        start_idx += hop_size
    end
    return frames
end

function _naive_rfft_mag(frame::Vector{Float64})
    n = length(frame)
    half = div(n, 2) + 1
    mag = zeros(Float64, half)
    for k in 0:(half - 1)
        acc = 0.0 + 0.0im
        for idx in 0:(n - 1)
            acc += frame[idx + 1] * cis(-2pi * k * idx / n)
        end
        mag[k + 1] = abs(acc)
    end
    return mag
end

function _rfft_mag(frame::Vector{Float64})
    if HAS_FFTW
        return abs.(FFTW.rfft(frame))
    end
    return _naive_rfft_mag(frame)
end

function _spectral_centroid(freqs::Vector{Float64}, magnitude::Vector{Float64})
    weighted = sum(freqs .* magnitude)
    total = sum(magnitude)
    return safe_div(weighted, total; default = 0.0)
end

function _spectral_rolloff(freqs::Vector{Float64}, power::Vector{Float64}; cutoff::Float64 = 0.85)
    total = sum(power)
    if total <= EPS64
        return 0.0
    end

    threshold = total * cutoff
    running = 0.0
    for idx in eachindex(power)
        running += power[idx]
        if running >= threshold
            return freqs[idx]
        end
    end
    return last(freqs)
end

function _estimate_bpm(flux::Vector{Float64}, onset_rate_hz::Float64, min_bpm::Float64, max_bpm::Float64)
    if length(flux) < 8 || onset_rate_hz <= EPS64
        return 120.0, 0.5
    end

    envelope = max.(flux .- mean(flux), 0.0)
    if maximum(envelope) <= EPS64
        return 120.0, 0.0
    end

    min_lag = max(1, floor(Int, 60.0 * onset_rate_hz / max_bpm))
    max_lag = min(length(envelope) - 1, ceil(Int, 60.0 * onset_rate_hz / min_bpm))
    if max_lag <= min_lag
        return 120.0, 0.5
    end

    auto_corr = Float64[]
    for lag in min_lag:max_lag
        left = @view envelope[1:(end - lag)]
        right = @view envelope[(1 + lag):end]
        push!(auto_corr, dot(left, right))
    end

    peak_value, peak_index = findmax(auto_corr)
    best_lag = min_lag + peak_index - 1
    bpm = 60.0 * onset_rate_hz / best_lag
    stability = clamp01(peak_value / (mean(abs.(auto_corr)) * 4.0 + EPS64))
    return bpm, stability
end

function _estimate_swing(flux::Vector{Float64})
    if length(flux) < 10
        return 1.0
    end

    threshold = mean(flux) + 0.35 * std(flux)
    peaks = Int[]
    for idx in 2:(length(flux) - 1)
        if flux[idx] >= threshold && flux[idx] > flux[idx - 1] && flux[idx] >= flux[idx + 1]
            push!(peaks, idx)
        end
    end

    if length(peaks) < 6
        return 1.0
    end

    intervals = diff(peaks)
    odd = Float64[]
    even = Float64[]
    for (idx, value) in enumerate(intervals)
        if isodd(idx)
            push!(odd, value)
        else
            push!(even, value)
        end
    end

    if isempty(odd) || isempty(even)
        return 1.0
    end

    ratio = safe_div(mean(odd), mean(even); default = 1.0)
    return clamp(ratio, 0.5, 1.5)
end

function _transient_density(flux::Vector{Float64}, duration_seconds::Float64)
    if isempty(flux)
        return 0.0
    end

    threshold = mean(flux) + std(flux)
    hits = count(value -> value > threshold, flux)
    return safe_div(hits, duration_seconds; default = 0.0)
end

function _energy_index(rms_dbfs::Float64, spectral_centroid::Float64, transient_density::Float64, bass_ratio::Float64)
    loudness_component = clamp01((rms_dbfs + 30.0) / 24.0)
    centroid_component = clamp01(spectral_centroid / 4500.0)
    transient_component = clamp01(transient_density / 12.0)

    return clamp01(
        0.36 * loudness_component +
        0.24 * transient_component +
        0.22 * bass_ratio +
        0.18 * centroid_component,
    )
end

function _danceability(bpm::Float64, rhythmic_stability::Float64, bass_ratio::Float64, swing_ratio::Float64)
    tempo_component = exp(-((bpm - 124.0) / 26.0)^2)
    swing_component = clamp01(1.0 - abs(swing_ratio - 1.0))

    return clamp01(
        0.36 * tempo_component +
        0.26 * rhythmic_stability +
        0.22 * bass_ratio +
        0.16 * swing_component,
    )
end

function extract_atoms(
    signal::AbstractVector{<:Real},
    sample_rate::Integer;
    track_id::AbstractString = "unknown",
    title::AbstractString = "Unknown Title",
    artist::AbstractString = "Unknown Artist",
    musical_key::AbstractString = "Unknown",
    config::AnalyzerConfig = AnalyzerConfig(),
)
    sample_rate > 0 || error("sample_rate must be > 0")
    !isempty(signal) || error("signal is empty")

    float_signal = _normalize_audio(Float64.(signal))
    duration_seconds = safe_div(length(float_signal), sample_rate; default = 0.0)

    frames = _frames(float_signal, config.frame_size, config.hop_size)
    window = _hann_window(config.frame_size)

    spectrum_length = div(config.frame_size, 2) + 1
    freqs = collect(0:(spectrum_length - 1)) .* (Float64(sample_rate) / config.frame_size)

    low_idx = findall(freq -> freq < 200.0, freqs)
    mid_idx = findall(freq -> 200.0 <= freq < 2000.0, freqs)
    high_idx = findall(freq -> freq >= 2000.0, freqs)

    centroids = Float64[]
    rolloffs = Float64[]
    flux = Float64[]

    low_energy = 0.0
    mid_energy = 0.0
    high_energy = 0.0

    previous_magnitude = nothing
    for frame in frames
        magnitude = _rfft_mag(frame .* window)
        power = magnitude .^ 2

        push!(centroids, _spectral_centroid(freqs, magnitude))
        push!(rolloffs, _spectral_rolloff(freqs, power))

        low_energy += sum(power[low_idx])
        mid_energy += sum(power[mid_idx])
        high_energy += sum(power[high_idx])

        if previous_magnitude !== nothing
            push!(flux, sum(max.(magnitude .- previous_magnitude, 0.0)))
        end
        previous_magnitude = magnitude
    end

    total_band_energy = low_energy + mid_energy + high_energy
    bass_ratio = clamp01(safe_div(low_energy, total_band_energy; default = 0.0))
    high_ratio = clamp01(safe_div(high_energy, total_band_energy; default = 0.0))

    rms_linear = sqrt(mean(abs2.(float_signal)) + EPS64)
    peak_linear = maximum(abs.(float_signal)) + EPS64
    rms_dbfs = 20.0 * log10(rms_linear)
    lufs = -0.691 + 10.0 * log10(mean(abs2.(float_signal)) + EPS64)
    crest_factor_db = 20.0 * log10(peak_linear / rms_linear)

    onset_rate_hz = safe_div(sample_rate, config.hop_size; default = 0.0)
    bpm, rhythmic_stability = _estimate_bpm(flux, onset_rate_hz, config.min_bpm, config.max_bpm)

    swing_ratio = _estimate_swing(flux)
    transient_density = _transient_density(flux, duration_seconds)

    spectral_centroid = isempty(centroids) ? 0.0 : mean(centroids)
    spectral_rolloff = isempty(rolloffs) ? 0.0 : mean(rolloffs)

    energy_index = _energy_index(rms_dbfs, spectral_centroid, transient_density, bass_ratio)
    danceability = _danceability(bpm, rhythmic_stability, bass_ratio, swing_ratio)

    return TrackAtoms(
        track_id = track_id,
        title = title,
        artist = artist,
        duration_seconds = duration_seconds,
        musical_key = musical_key,
        bpm = bpm,
        rms_dbfs = rms_dbfs,
        loudness_lufs = lufs,
        crest_factor_db = crest_factor_db,
        spectral_centroid_hz = spectral_centroid,
        spectral_rolloff_hz = spectral_rolloff,
        transient_density = transient_density,
        bass_ratio = bass_ratio,
        high_ratio = high_ratio,
        rhythmic_stability = rhythmic_stability,
        swing_ratio = swing_ratio,
        energy_index = energy_index,
        danceability = danceability,
    )
end
