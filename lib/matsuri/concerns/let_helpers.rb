# frozen_string_literal: true

module Matsuri
  module Concerns
    # Helpers for folding lets into a structure. Each answers a value or
    # nil, and nil is what .compact drops, so both sit on the entry they
    # govern, where the structure is assembled (docs/patterns/let.md).
    module LetHelpers
      # Answers the block's value when the condition holds, else nil.
      # Example:
      #   let(:use_keyfile?) { false }
      #   let(:volumes)      { [maybe(use_keyfile?) { keyfile_volume }].compact }
      def maybe(cond)
        yield if cond
      end

      # Answers the value, or nil when it is nil or an empty collection,
      # so a fold with nothing left answers the identity of the fold
      # above it. Strings and false are values and pass through.
      # Example:
      #   let(:spec) { { securityContext: present_or_nil(security_context) }.compact }
      def present_or_nil(value)
        value unless value.nil? || (!value.is_a?(String) && value.respond_to?(:empty?) && value.empty?)
      end
    end
  end
end
