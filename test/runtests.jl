using Test

include(joinpath(@__DIR__, "..", "src", "GENIE.jl"))
using .GENIE

@testset "GENIE Core" begin
    techno_atoms = TrackAtoms(
        track_id = "t_tech",
        title = "Test Techno",
        artist = "Unit",
        duration_seconds = 360,
        musical_key = "8A",
        bpm = 129.0,
        rms_dbfs = -9.8,
        loudness_lufs = -7.9,
        crest_factor_db = 9.4,
        spectral_centroid_hz = 1860.0,
        spectral_rolloff_hz = 6200.0,
        transient_density = 8.9,
        bass_ratio = 0.44,
        high_ratio = 0.23,
        rhythmic_stability = 0.88,
        swing_ratio = 1.01,
        energy_index = 0.87,
        danceability = 0.86,
    )

    house_atoms = TrackAtoms(
        track_id = "t_house",
        title = "Test House",
        artist = "Unit",
        duration_seconds = 355,
        musical_key = "9A",
        bpm = 124.0,
        rms_dbfs = -10.7,
        loudness_lufs = -8.8,
        crest_factor_db = 10.7,
        spectral_centroid_hz = 1665.0,
        spectral_rolloff_hz = 5550.0,
        transient_density = 6.9,
        bass_ratio = 0.40,
        high_ratio = 0.21,
        rhythmic_stability = 0.86,
        swing_ratio = 1.03,
        energy_index = 0.79,
        danceability = 0.90,
    )

    trance_atoms = TrackAtoms(
        track_id = "t_trance",
        title = "Test Trance",
        artist = "Unit",
        duration_seconds = 430,
        musical_key = "10A",
        bpm = 138.0,
        rms_dbfs = -10.9,
        loudness_lufs = -9.0,
        crest_factor_db = 11.8,
        spectral_centroid_hz = 2440.0,
        spectral_rolloff_hz = 7100.0,
        transient_density = 5.5,
        bass_ratio = 0.35,
        high_ratio = 0.31,
        rhythmic_stability = 0.81,
        swing_ratio = 0.99,
        energy_index = 0.82,
        danceability = 0.81,
    )

    techno = classify_track(techno_atoms)
    house = classify_track(house_atoms)
    trance = classify_track(trance_atoms)

    @test !isempty(techno.genre_rank)
    @test techno.primary_genre in ("techno", "house")

    rec = transition_recommendation(techno, house)
    @test 0.0 <= rec.score <= 1.0
    @test rec.harmonic_score >= 0.7

    library = [techno, house, trance]
    plan = plan_set(techno, library; config = SetPlanConfig(duration_minutes = 45, narrative = :peak_time))

    @test length(plan.tracks) >= 2
    @test length(plan.transitions) == length(plan.tracks) - 1
    @test plan.estimated_duration.value > 0
end

@testset "Category Theory + Curry-Howard Proofs" begin
    pair = and_intro("kick", 808)
    swapped = product_commutes(pair)
    @test and_elim_left(swapped) == 808
    @test and_elim_right(swapped) == "kick"

    nested = and_intro("a", and_intro(2, 3.0))
    assoc = product_associates(nested)
    back = product_associates_inv(assoc)
    @test and_elim_left(and_elim_left(assoc)) == "a"
    @test and_elim_right(and_elim_left(assoc)) == 2
    @test and_elim_right(assoc) == 3.0
    @test and_elim_left(back) == "a"
    @test and_elim_left(and_elim_right(back)) == 2
    @test and_elim_right(and_elim_right(back)) == 3.0

    left_case = or_intro_left(7, String)
    right_case = or_intro_right("hi", Int)
    @test or_elim(left_case, x -> x + 1, s -> length(s)) == 8
    @test or_elim(right_case, x -> x + 1, s -> length(s)) == 2

    implies_positive = (n::Int) -> n > 0
    @test modus_ponens(5, implies_positive)

    compose_chain = implication_transitive((x::Int) -> x + 2, (x::Int) -> x * 3)
    @test compose_chain(4) == 18

    f = (p::And{Int, Int}) -> and_elim_left(p) - and_elim_right(p)
    curried = curry(f)
    uncurried = uncurry(curried)
    @test curried(10)(3) == 7
    @test uncurried(and_intro(10, 3)) == 7

    dn = double_negation_intro(42)
    @test dn isa Not{Not{Int}}

    # ex_falso is structurally present: Bottom -> A.
    @test hasmethod(ex_falso, Tuple{Type{Int}, Any})

    @test verify_category_laws(6, x -> x + 1, x -> x * 2, x -> x - 4)
end
