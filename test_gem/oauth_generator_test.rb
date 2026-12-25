# The generator's own behaviour, under Ruby: what it writes, edits, leaves
# alone and refuses. That the result compiles and works is
# script/generator-e2e's to show.
#
#   ruby -I PATH_TO_CYBERTRAIN -I lib test_gem/oauth_generator_test.rb
require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "cybertrain/generators/oauth_generator"

class OauthGeneratorTest < Minitest::Test
  FILES = {
    "spin.toml" => "[package]\nname = \"shop\"\n\n[dependencies]\ncybertrain = { path = \"..\" }\n",
    "bin/shop.rb" => "require \"cybertrain/core\"\nrequire_relative \"../config/app\"\n",
    "bin/db.rb" => "require \"cybertrain/core\"\nrequire_relative \"../config/app\"\n",
    "config/app.rb" => "# Settings.\nCybertrain.configure do |c|\n  c.setting_string :base_url, env: \"SHOP_BASE_URL\", default: \"\"\nend\n",
    "config/routes.rb" => "Cybertrain::Routes.draw do\n  resource :session\nend\n",
    "app/models/user.rb" => "# A user.\nclass User\n  MIN = 8\nend\n",
    "app/controllers/concerns/authentication.rb" => "module Authentication\nend\n",
    "app/controllers/passwords_controller.rb" => "class PasswordsController\nend\n",
    "app/controllers/registrations_controller.rb" => "class RegistrationsController\nend\n",
    "app/views/sessions/new.html.erb" => "<h1>x</h1>\n\n<%= form_with(url: a) do |f| %>\n  <% if b %>\n  <% end %>\n<% end %>\n",
    "app/views/accounts/edit.html.erb" => "<h1><%= t(\".title\") %></h1>\n\n<p>x</p>\n"
  }.freeze

  def setup
    @root = Dir.mktmpdir
    FILES.each { |path, text| put(path, text) }
  end

  def teardown = FileUtils.remove_entry(@root)

  def put(path, text)
    full = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, text)
  end

  def read(path) = File.read(File.join(@root, path), encoding: "UTF-8")
  def exist?(path) = File.exist?(File.join(@root, path))

  # Runs it and answers what it printed.
  def generate(*args, force: false)
    capture_io { Cybertrain::Generators::OauthGenerator.new(@root, args, force: force).generate }.first
  end

  def refusal(*args)
    before = snapshot
    error = assert_raises(Cybertrain::CLI::InvalidArgument) { generate(*args) }
    assert_equal before, snapshot, "a refused run changed the application"
    error.message
  end

  def snapshot
    Dir.glob("**/*", base: @root).select { |path| File.file?(File.join(@root, path)) }.sort.to_h { |path| [path, read(path)] }
  end

  def test_it_connects_the_files_it_writes
    out = generate("x", "line")
    assert_includes out, "/auth/line/callback"
    assert_match(/^spinel-oauth = \{ git = ".*\/spinel-oauth", ref = "v0\.1\.0" \}$/, read("spin.toml"))
    assert_match(/^spinel-oauth-line = /, read("spin.toml"))
    refute_includes read("spin.toml"), "facebook"
    config = read("config/app.rb")
    assert config.start_with?("require_relative \"../lib/oauth_providers\"\n\n# Settings.\n")
    assert_includes config, "c.setting_string :x_client_secret, env: \"X_CLIENT_SECRET\", default: \"\", secret: true\n"
    assert_includes read("app/models/user.rb"), "class User\n  # The accounts"
    assert read("app/views/sessions/new.html.erb").end_with?("<% end %>\n\n<%= render \"oauth/sign_in\" %>\n")
    assert_includes read("app/controllers/oauth_controller.rb"), "set SHOP_BASE_URL to"
    assert_equal 1, Dir.glob(File.join(@root, "db/migrate/*_create_identities.rb")).size
  end

  def test_no_template_mark_is_left
    [true, false].each do |sign_up|
      File.delete(File.join(@root, "app/controllers/registrations_controller.rb")) unless sign_up
      generate("x", force: true)
      snapshot.each { |path, text| refute_match(/@[A-Z_]{2,}( \w+)?@/, text, path) }
    end
  end

  def test_run_again_it_changes_nothing
    generate("x")
    before = snapshot
    generate("x")
    assert_equal before, snapshot
  end

  def test_run_again_with_another_provider_it_adds_that_one
    generate("x")
    put("app/views/connections/index.html.erb", "<p>連携</p>\n")
    generate("facebook")
    assert_equal "<p>連携</p>\n", read("app/views/connections/index.html.erb")
    providers = read("lib/oauth_providers.rb")
    assert_operator providers.index("XProvider.new"), :<, providers.index("FacebookProvider.new")
    assert_equal 1, read("config/app.rb").scan("x_client_id").size
    assert_includes read("config/app.rb"), "facebook_client_id"
  end

  def test_an_edited_providers_file_stays_and_the_lines_are_printed
    generate("x")
    put("lib/oauth_providers.rb", "#{read("lib/oauth_providers.rb")}# mine\n")
    out = generate("line")
    refute_includes read("lib/oauth_providers.rb"), "LineProvider"
    assert_includes out, "SpinelOauth::LineProvider.new("
  end

  def test_an_edit_without_its_place_is_printed
    put("app/views/sessions/new.html.erb", "<p>mine</p>\n")
    out = generate("x")
    assert_equal "<p>mine</p>\n", read("app/views/sessions/new.html.erb")
    assert_includes out, "app/views/sessions/new.html.erb: add\n    <%= render \"oauth/sign_in\" %>"
  end

  def test_an_application_that_invites_gets_no_sign_up
    File.delete(File.join(@root, "app/controllers/registrations_controller.rb"))
    generate("x")
    refute exist?("app/controllers/oauth_emails_controller.rb")
    refute_includes read("config/routes.rb"), "oauth_email"
    refute_includes read("app/models/identity.rb"), "sign_up"
    refute_includes read("config/locales/oauth.ja.yml"), "oauth_emails"
  end

  def test_an_application_with_confirmed_addresses
    generate("x")
    refute_includes read("app/models/identity.rb"), "confirmed_at"
    put("app/models/user.rb", "class User\n  def confirmed? = true\nend\n")
    generate("x", force: true)
    assert_includes read("app/models/identity.rb"), "    user.confirmed_at = Time.current\n"
  end

  def test_another_ones_package
    generate("my_idp", "--package", "git@github.com:me/spinel-oauth-my-idp@v1.0.0")
    assert_includes read("spin.toml"), "spinel-oauth-my-idp = { git = \"git@github.com:me/spinel-oauth-my-idp\", ref = \"v1.0.0\" }"
    assert_includes read("lib/oauth_providers.rb"), "require \"spinel-oauth-my-idp\"\n"
    assert_includes read("lib/oauth_providers.rb"), "SpinelOauth::MyIdpProvider.new(c.string_setting(:my_idp_client_id)"
    assert_includes read("config/app.rb"), "env: \"MY_IDP_CLIENT_ID\""
  end

  def test_a_file_of_the_applications_own_is_not_overwritten
    put("app/controllers/connections_controller.rb", "class ConnectionsController\nend\n")
    assert_includes refusal("x"), "app/controllers/connections_controller.rb already exists"
  end

  def test_what_it_refuses
    assert_includes refusal, "usage:"
    assert_includes refusal("github"), "no provider \"github\" (x, facebook, line)"
    assert_includes refusal("My", "--package", "https://a.example/b@v1"), "bad provider name"
    assert_includes refusal("mine", "--package", "https://a.example/b"), "GIT_URL@REF"
    assert_includes refusal("a", "b", "--package", "https://a.example/b@v1"), "usage:"
    File.delete(File.join(@root, "app/controllers/concerns/authentication.rb"))
    assert_includes refusal("x"), "generate authentication"
  end
end
