using BlackBoxOptimFork
using Test

const NumTestRepetitions = 100

random_candidate(n, lo, hi) =
    BlackBoxOptimFork.Candidate{Float64}([clamp(randn(), lo, hi) for _ in 1:n])
