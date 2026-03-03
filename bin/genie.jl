#!/usr/bin/env julia

using Pkg
Pkg.activate(joinpath(@__DIR__, ".."); io = devnull)

using GENIE

const USAGE = """
GENIE.jl CLI

Usage:
  julia --project bin/genie.jl --help
  julia --project bin/genie.jl analyze-wav <path.wav> [--track-id ID] [--title TITLE] [--artist ARTIST] [--key C#m] [--out output.toml]
  julia --project bin/genie.jl classify-library <library.toml> [--out output.toml]
  julia --project bin/genie.jl plan-set <library.toml> --seed TRACK_ID [--minutes 90] [--narrative peak_time|warmup|journey] [--out output.toml]
"""

function parse_args(args::Vector{String})
    positionals = String[]
    flags = Dict{String, String}()

    idx = 1
    while idx <= length(args)
        token = args[idx]
        if startswith(token, "--")
            key = replace(token[3:end], '-' => '_')
            if idx == length(args) || startswith(args[idx + 1], "--")
                flags[key] = "true"
                idx += 1
            else
                flags[key] = args[idx + 1]
                idx += 2
            end
        else
            push!(positionals, token)
            idx += 1
        end
    end

    return positionals, flags
end

string_flag(flags::Dict{String, String}, key::String, default::String = "") = get(flags, key, default)
int_flag(flags::Dict{String, String}, key::String, default::Int) = parse(Int, get(flags, key, string(default)))

function handle_analyze(positionals::Vector{String}, flags::Dict{String, String})
    length(positionals) >= 2 || error("analyze-wav requires <path.wav>")
    wav_path = positionals[2]

    analysis = analyze_wav_file(
        wav_path;
        track_id = string_flag(flags, "track_id", splitext(basename(wav_path))[1]),
        title = string_flag(flags, "title", splitext(basename(wav_path))[1]),
        artist = string_flag(flags, "artist", "Unknown Artist"),
        musical_key = string_flag(flags, "key", "Unknown"),
    )

    println(track_report(analysis))

    if haskey(flags, "out")
        out_path = flags["out"]
        save_analyses_toml(out_path, [analysis])
        println("\nSaved analysis: $(out_path)")
    end
end

function handle_classify(positionals::Vector{String}, flags::Dict{String, String})
    length(positionals) >= 2 || error("classify-library requires <library.toml>")
    library_path = positionals[2]

    analyses = load_library_toml(library_path)
    println("Classified $(length(analyses)) tracks")

    for analysis in analyses
        println("- $(analysis.atoms.track_id): $(analysis.primary_genre)")
    end

    if haskey(flags, "out")
        out_path = flags["out"]
        save_analyses_toml(out_path, analyses)
        println("Saved classifications: $(out_path)")
    end
end

function handle_plan(positionals::Vector{String}, flags::Dict{String, String})
    length(positionals) >= 2 || error("plan-set requires <library.toml>")
    haskey(flags, "seed") || error("plan-set requires --seed TRACK_ID")

    library_path = positionals[2]
    seed_id = flags["seed"]

    analyses = load_library_toml(library_path)

    narrative = Symbol(string_flag(flags, "narrative", "peak_time"))
    config = SetPlanConfig(
        duration_minutes = int_flag(flags, "minutes", 90),
        narrative = narrative,
    )

    plan = plan_set_by_id(seed_id, analyses; config = config)
    println(plan_report(plan))

    if haskey(flags, "out")
        out_path = flags["out"]
        save_set_plan_toml(out_path, plan)
        println("\nSaved set plan: $(out_path)")
    end
end

function main()
    if isempty(ARGS)
        println(USAGE)
        return
    end

    if ARGS[1] in ["--help", "-h", "help"]
        println(USAGE)
        return
    end

    positionals, flags = parse_args(ARGS)
    command = positionals[1]

    if command == "analyze-wav"
        handle_analyze(positionals, flags)
        return
    end

    if command == "classify-library"
        handle_classify(positionals, flags)
        return
    end

    if command == "plan-set"
        handle_plan(positionals, flags)
        return
    end

    error("Unknown command: $(command)")
end

try
    main()
catch err
    println(stderr, "GENIE error: $(err)")
    println(stderr, "")
    println(stderr, USAGE)
    exit(1)
end
