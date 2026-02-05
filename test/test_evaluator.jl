function evaluator_tests(make_eval::Function)
    @testset "Basic evaluation with a single-objective function to be minimized" begin
        e = make_eval()
        @test BlackBoxOptimFork.num_evals(e) == 0

        fit1 = fitness([0.0, 1.0], e)
        @test BlackBoxOptimFork.num_evals(e) == 1
        @test BlackBoxOptimFork.last_fitness(e) == fit1

        fit2 = fitness([2.0, 1.0], e)
        @test BlackBoxOptimFork.num_evals(e) == 2
        @test BlackBoxOptimFork.last_fitness(e) == fit2

        @test BlackBoxOptimFork.numdims(e) == 2

        @test BlackBoxOptimFork.is_better(0.0, 1.0, e)
        @test BlackBoxOptimFork.is_better(0.0, -1.0, e) == false

        a, b = [0.0, 0.5], [1.0, 1.0]

        @test BlackBoxOptimFork.is_better(a, 1.0, e)
        @test BlackBoxOptimFork.last_fitness(e) == 0.25

        @test BlackBoxOptimFork.is_better(b, 1.0, e) == false
        @test BlackBoxOptimFork.last_fitness(e) == 2.0

        @test BlackBoxOptimFork.best_of(a, b, e) == (a, 0.25)
        @test BlackBoxOptimFork.best_of(b, a, e) == (a, 0.25)
        BlackBoxOptimFork.shutdown!(e)
    end

    @testset "update_fitness!()" begin
        e = make_eval()

        candidates = [random_candidate(2, -1.0, 1.0) for i in 1:10]
        BlackBoxOptimFork.update_fitness!(e, candidates)
        @test BlackBoxOptimFork.num_evals(e) == length(candidates)
        @test all(c -> isfinite(c.fitness), candidates)
        BlackBoxOptimFork.shutdown!(e)
    end

    @testset "rank_by_fitness!()" begin
        e = make_eval()

        candidates = [random_candidate(2, -1.0, 1.0) for i in 1:10]
        # partially evaluate fitness
        BlackBoxOptimFork.update_fitness!(e, candidates[1:5])
        @test BlackBoxOptimFork.num_evals(e) == 5
        # complete fitness evaluation and sort by it
        BlackBoxOptimFork.rank_by_fitness!(e, candidates)
        @test BlackBoxOptimFork.num_evals(e) == 10
        @test sortperm(candidates, by = fitness) == collect(1:10)
        BlackBoxOptimFork.shutdown!(e)
    end
end

function multiobj_evaluator_tests(make_eval::Function)
    @testset "multi-objective problem" begin
        schaffer1(x) = (sum(abs2, x), sum(xx -> abs2(xx - 2.0), x))
        p = BlackBoxOptimFork.FunctionBasedProblem(schaffer1, "Schaffer1", ParetoFitnessScheme{2}(is_minimizing=true),
                                               RectSearchSpace(5, (-10.0, 10.0)))
        a = EpsBoxArchive(EpsBoxDominanceFitnessScheme(fitness_scheme(p)), max_size=100)

        e = make_eval(p, a)
        fit1 = fitness([0.0, 1.0, 2.0, 3.0, 4.0], e)
        @test BlackBoxOptimFork.num_evals(e) == 1
        @test BlackBoxOptimFork.last_fitness(e) == fit1.orig

        fit2 = fitness([0.0, -1.0, -2.0, -3.0, -4.0], e)
        @test BlackBoxOptimFork.num_evals(e) == 2
        @test BlackBoxOptimFork.last_fitness(e) == fit2.orig

        BlackBoxOptimFork.shutdown!(e)
    end
end

@testset "Evaluator" begin
    # Set up a small example problem
    f(x) = sum(abs2, x)
    p = minimization_problem(f, "", (-1.0, 1.0), 2)
    @testset "ProblemEvaluator" begin
        evaluator_tests(() -> BlackBoxOptimFork.ProblemEvaluator(p))
    end

    @testset "rank_by_fitness!()" begin
        e = BlackBoxOptimFork.ProblemEvaluator(p)

        candidates = [random_candidate(2, -1.0, 1.0) for i in 1:10]
        # partially evaluate fitness
        BlackBoxOptimFork.update_fitness!(e, candidates[1:5])
        @test BlackBoxOptimFork.num_evals(e) == 5
        # complete fitness evaluation and sort by it
        BlackBoxOptimFork.rank_by_fitness!(e, candidates)
        @test BlackBoxOptimFork.num_evals(e) == 10
        @test sortperm(candidates, by = fitness) == collect(1:10)
    end

    @testset "ParallelEvaluator" begin
        using Distributed

        evaluator_tests(() -> BlackBoxOptimFork.ParallelEvaluator(p, pids=workers()))
        multiobj_evaluator_tests((p, a) -> BlackBoxOptimFork.ParallelEvaluator(p, a))
    end

    # This freezes testing on Julia 1.6 on MacOS (not tested on Win or Linux yet).
    # Skip this for now so we can make a release with updated dependencies.
    #@testset "MultithreadEvaluator" begin
    #    if Threads.nthreads() > 1
    #        evaluator_tests(() -> BlackBoxOptimFork.MultithreadEvaluator(p))
    #        multiobj_evaluator_tests((p, a) -> BlackBoxOptimFork.MultithreadEvaluator(p, a))
    #    else
    #        @warn "MultithreadEvaluator tests require >1 threads, $(Threads.nthreads()) found, use JULIA_NUM_THREADS"
    #        @test_skip Threads.nthreads() > 1
    #    end
    #end
end
