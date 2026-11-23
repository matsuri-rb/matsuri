# frozen_string_literal: true

module Matsuri
  module Kubernetes
    # A ServiceAccount as a resource definition, so a stack can deliver
    # the identity alongside the workloads that run as it:
    #
    #   needs :service_account, 'app'
    #   needs :deployment,      'app-web'
    #
    # The cluster DSL's service_account declares the same kind for
    # cluster-wide convergence (matsuri reconcile), where the namespace
    # is written out. This one is addressed by name and takes its
    # namespace the way every other resource does.
    #
    # https://kubernetes.io/docs/reference/kubernetes-api/authentication-resources/service-account-v1/
    class ServiceAccount < Matsuri::Kubernetes::Base
      let(:api_version) { 'v1' }
      let(:kind)        { 'ServiceAccount' }

      # A ServiceAccount has no spec; its optional fields sit at the top
      # level and fold away when the definition does not state them.
      let(:manifest) do
        {
          apiVersion: api_version,
          kind:       kind,
          metadata:   final_metadata,

          automountServiceAccountToken: automount_service_account_token,
          imagePullSecrets:             image_pull_secrets,
          secrets:                      secrets
        }.compact
      end

      # Same name as the pod's let: nil defers to the cluster default.
      let(:automount_service_account_token) { nil }
      let(:image_pull_secrets)              { nil }
      let(:secrets)                         { nil }

      # Helpers
      def image_pull_secret(name)
        { name: name }
      end

      class << self
        def load_path
          Matsuri::Config.service_accounts_path
        end

        def definition_module_name
          'ServiceAccounts'
        end
      end
    end
  end
end
