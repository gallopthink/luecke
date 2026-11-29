namespace :learning do
  desc "Run the adaptive-engine simulation study and print a markdown report (SEEDS=8)"
  task simulate: :environment do
    seeds = (ENV["SEEDS"] || 8).to_i
    study = Learning::Simulation::Study.new
    puts "## Weak spots (static weakness)"
    pp study.weak_spots(seeds: seeds)
    puts "## Advancement (practice gain, start A1)"
    pp study.advancement(seeds: seeds)
    puts "## Convergence"
    pp study.convergence(seeds: seeds)
    puts "## Profile"
    pp study.profile(seeds: seeds)
  end
end
