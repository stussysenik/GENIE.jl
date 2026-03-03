module GENIE

using Dates
using LinearAlgebra
using Printf
using Statistics
using TOML

include("units.jl")
include("models.jl")
include("audio_atoms.jl")
include("genre_engine.jl")
include("dj_engine.jl")
include("set_planner.jl")
include("io.jl")
include("category_proofs.jl")

export AnalyzerConfig
export Hertz, BPM, DecibelFS, LUFS, Seconds
export GenreScore, TrackAtoms, TrackAnalysis
export TransitionRecommendation, SetPlanConfig, PlannedTransition, SetPlan
export Top, Bottom, And, Left, Right, Either, Not
export extract_atoms, classify_track, classify_tracks, infer_genres
export key_to_camelot, harmonic_compatibility, tempo_compatibility
export transition_recommendation, suggest_next_tracks
export plan_set, plan_set_by_id
export read_wav_pcm16, analyze_wav_file
export load_library_toml, save_analyses_toml, save_set_plan_toml
export track_report, plan_report
export id_morphism, compose_morphisms
export and_intro, and_elim_left, and_elim_right
export or_intro_left, or_intro_right, or_elim
export curry, uncurry
export modus_ponens, implication_transitive
export product_commutes, product_associates, product_associates_inv
export double_negation_intro, ex_falso
export verify_category_laws

end
