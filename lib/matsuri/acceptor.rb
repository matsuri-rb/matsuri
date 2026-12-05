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
    # Accepted transforms fold with the same helpers as resources.
    include Matsuri::Concerns::LetHelpers

    # Another registered acceptor's surface over a raw value. An
    # acceptor that shares a document with others reads the common part
    # through the acceptor that owns it, and names what it takes:
    #
    #   let(:shared)    { acceptor('shared', options) }
    #   let(:namespace) { shared.namespace }
    def acceptor(name, raw)
      Matsuri::Registry.acceptor(name).new(raw)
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
