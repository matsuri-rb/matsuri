# frozen_string_literal: true

require 'rlet'
require 'rlet/lazy_options'

module Matsuri
  # An acceptor admits a value whose vocabulary matsuri does not own, such as
  # a stack-config artifact. The raw value arrives whole as options; the lets
  # declared here are the accepted surface, and members read the acceptor
  # instead of the raw value. Fields the acceptor does not declare are
  # ignored. Reads the acceptor does not declare raise NoMethodError. There
  # is no fallback to the underlying value.
  #
  # The empty value belongs to the acceptor: every declared read is total
  # over nil, because what nil means is collection-specific. A scalar
  # surface reads options whole (options || default); a hash-shaped surface
  # anchors once with let(:artifact) { options || {} } and reads fields off
  # the anchor.
  class Acceptor
    include Let
    include RLet::LazyOptions

    # Accepted transforms fold: a value that exists only in one regime
    # answers nil outside it. Same idiom as the manifest layer's maybe.
    def maybe(cond)
      yield if cond
    end

    # An empty collection answers nil, as nil does. Same idiom as the
    # manifest layer's present_or_nil.
    def present_or_nil(value)
      value unless value.nil? || (!value.is_a?(String) && value.respond_to?(:empty?) && value.empty?)
    end

    class << self
      def load_path
        Matsuri::Config.acceptors_path
      end

      def definition_module_name
        'Acceptors'
      end
    end
  end
end
