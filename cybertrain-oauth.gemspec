Gem::Specification.new do |spec|
  spec.name = "cybertrain-oauth"
  spec.version = "0.1.0"
  spec.summary = "cybertrain generate oauth: sign-in with X, Facebook, LINE and others"
  spec.description = "A generator for CyberTrain applications: the routes, controllers, views, migration and tests " \
                     "of sign-in with an OAuth 2.0 provider, on the spinel-oauth packages."
  spec.authors = ["Saeki Mototsune"]
  spec.homepage = "https://github.com/saeki-mototsune/spinel-oauth"
  spec.license = "MIT"
  spec.metadata = { "source_code_uri" => spec.homepage, "rubygems_mfa_required" => "true" }
  # The generator and its templates; the spin package beside them is not in
  # the gem.
  spec.files = Dir["lib/**/*"].select { |path| File.file?(path) } + ["LICENSE", "README.md"]
  spec.required_ruby_version = ">= 3.2"
  spec.add_dependency "cybertrain", ">= 0.6.1", "< 0.8"
end
