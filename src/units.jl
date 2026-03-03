abstract type EngineeringUnit end

struct Hertz <: EngineeringUnit
    value::Float64
end

struct BPM <: EngineeringUnit
    value::Float64
end

struct DecibelFS <: EngineeringUnit
    value::Float64
end

struct LUFS <: EngineeringUnit
    value::Float64
end

struct Seconds <: EngineeringUnit
    value::Float64
end

Hertz(value::Real) = Hertz(Float64(value))
BPM(value::Real) = BPM(Float64(value))
DecibelFS(value::Real) = DecibelFS(Float64(value))
LUFS(value::Real) = LUFS(Float64(value))
Seconds(value::Real) = Seconds(Float64(value))

Base.show(io::IO, v::Hertz) = print(io, @sprintf("%.2f Hz", v.value))
Base.show(io::IO, v::BPM) = print(io, @sprintf("%.2f BPM", v.value))
Base.show(io::IO, v::DecibelFS) = print(io, @sprintf("%.2f dBFS", v.value))
Base.show(io::IO, v::LUFS) = print(io, @sprintf("%.2f LUFS", v.value))
Base.show(io::IO, v::Seconds) = print(io, @sprintf("%.2f s", v.value))

const EPS64 = 1e-12

clamp01(value::Real) = clamp(Float64(value), 0.0, 1.0)

function safe_div(numerator::Real, denominator::Real; default::Float64 = 0.0)
    d = Float64(denominator)
    return abs(d) <= EPS64 ? default : Float64(numerator) / d
end
