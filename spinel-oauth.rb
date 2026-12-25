# spinel-oauth: sign-in with OAuth 2.0 providers (the authorization code
# flow, for a server that keeps a client secret), for Spinel, in Ruby.
#
# `require "spinel-oauth"` loads SpinelOauth::Client and what it runs on.
# A provider is a subclass of SpinelOauth::Provider, in a package of its
# own (spinel-oauth-x, spinel-oauth-facebook, spinel-oauth-line). The library opens no
# connection: a program subclasses SpinelOauth::Transport and sends
# through the HTTP client it already has.
require "spinel-oauth/client"

module SpinelOauth
  VERSION = "0.1.0"
end
