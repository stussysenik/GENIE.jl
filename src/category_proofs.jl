const Bottom = Union{}

struct Top
end

struct And{A, B}
    left::A
    right::B
end

struct Left{A, B}
    value::A
end

struct Right{A, B}
    value::B
end

const Either{A, B} = Union{Left{A, B}, Right{A, B}}

"""
Not{A} is the proposition A -> Bottom.
Its value is a function that would map any A witness to contradiction.
"""
struct Not{A}
    f::Function
end

(n::Not{A})(a::A) where {A} = n.f(a)

# Category core: identity and composition in the category of Julia types/functions.
id_morphism(x) = x
compose_morphisms(f::Function, g::Function) = x -> f(g(x))

# Product (conjunction) introduction/elimination.
and_intro(a::A, b::B) where {A, B} = And{A, B}(a, b)
and_elim_left(p::And{A, B}) where {A, B} = p.left
and_elim_right(p::And{A, B}) where {A, B} = p.right

# Coproduct (disjunction) introduction/elimination.
or_intro_left(a::A, ::Type{B}) where {A, B} = Left{A, B}(a)
or_intro_right(b::B, ::Type{A}) where {A, B} = Right{A, B}(b)

function or_elim(e::Either{A, B}, on_left::Function, on_right::Function) where {A, B}
    if e isa Left{A, B}
        l = e::Left{A, B}
        return on_left(l.value)
    end

    r = e::Right{A, B}
    return on_right(r.value)
end

# Exponentials (implication): currying isomorphism in CCC terms.
curry(f::Function) = a -> b -> f(and_intro(a, b))
uncurry(f::Function) = pair -> f(and_elim_left(pair))(and_elim_right(pair))

# Proof terms (theorems).
modus_ponens(a::A, implication::Function) where {A} = implication(a)
implication_transitive(f::Function, g::Function) = x -> g(f(x))

product_commutes(pair::And{A, B}) where {A, B} = and_intro(pair.right, pair.left)

function product_associates(pair::And{A, And{B, C}}) where {A, B, C}
    return and_intro(and_intro(pair.left, pair.right.left), pair.right.right)
end

function product_associates_inv(pair::And{And{A, B}, C}) where {A, B, C}
    return and_intro(pair.left.left, and_intro(pair.left.right, pair.right))
end

function double_negation_intro(a::A) where {A}
    return Not{Not{A}}(not_a -> not_a(a))
end

function ex_falso(::Type{T}, absurd) where {T}
    impossible = absurd::Bottom
    return impossible
end

function verify_category_laws(sample, f::Function, g::Function, h::Function)
    left_assoc = compose_morphisms(h, compose_morphisms(g, f))(sample)
    right_assoc = compose_morphisms(compose_morphisms(h, g), f)(sample)

    left_identity = compose_morphisms(f, id_morphism)(sample) == f(sample)
    right_identity = compose_morphisms(id_morphism, f)(sample) == f(sample)

    return left_assoc == right_assoc && left_identity && right_identity
end
