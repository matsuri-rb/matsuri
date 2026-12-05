# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'pod manifest' do
  let(:manifest) { JSON.parse(Matsuri::Registry.pod('hello').new.to_json) }

  it 'renders the golden manifest' do
    expect(manifest).to eq(
      'apiVersion' => 'v1',
      'kind'       => 'Pod',
      'metadata'   => {
        'name'      => 'hello',
        'namespace' => 'specs',
        'labels'    => {
          'matsuri-name' => 'hello',
          'matsuri-env'  => 'dev',
          'namespace'    => 'specs'
        },
        'annotations' => {}
      },
      'spec' => {
        'containers' => [{ 'name' => 'hello', 'image' => 'nginx:1.25' }]
      }
    )
  end

  it 'defaults each resource request to its own limit' do
    klass = Matsuri.define(:pod, 'limits-only', inherits: 'hello') do
      let(:cpu_limit) { '500m' }
      let(:mem_limit) { '1Gi' }
      let(:spec)      { { containers: [container] } }
      let(:container) { { name: 'c', image: 'i', resources: resources } }
    end
    rendered = JSON.parse(klass.new.to_json)

    expect(rendered['spec']['containers'][0]['resources']).to eq(
      'requests' => { 'cpu' => '500m', 'memory' => '1Gi' },
      'limits'   => { 'cpu' => '500m', 'memory' => '1Gi' }
    )
  end

  it 'merges a metadata override over default_metadata' do
    klass = Matsuri.define(:pod, 'metadata-merge', inherits: 'hello') do
      let(:metadata) { { finalizers: ['matsuri.spec/golden'] } }
    end
    rendered = JSON.parse(klass.new.to_json)

    expect(rendered['metadata']['finalizers']).to eq ['matsuri.spec/golden']
    expect(rendered['metadata']['name']).to eq 'metadata-merge'
  end

  it 'answers nil for an empty collection with present_or_nil' do
    pod = Matsuri::Registry.pod('hello').new

    expect(pod.present_or_nil({})).to be_nil
    expect(pod.present_or_nil([])).to be_nil
    expect(pod.present_or_nil(nil)).to be_nil
    expect(pod.present_or_nil('fsGroup' => 1000)).to eq('fsGroup' => 1000)
    expect(pod.present_or_nil('')).to eq ''
    expect(pod.present_or_nil(false)).to be false
  end
  it 'states a seccomp profile for the pod and for the container' do
    klass = Matsuri.define(:pod, 'seccomp', inherits: 'web') do
      let(:pod_seccomp_profile) { { type: 'RuntimeDefault' } }
      let(:seccomp_profile)     { { type: 'Localhost', localhostProfile: 'profiles/audit.json' } }
      let(:container)           { { name: 'web', image: 'app:1', securityContext: security_context } }
    end
    rendered = JSON.parse(klass.new.to_json)

    expect(rendered['spec']['securityContext']).to eq('seccompProfile' => { 'type' => 'RuntimeDefault' })
    expect(rendered['spec']['containers'][0]['securityContext']).to eq(
      'seccompProfile' => { 'type' => 'Localhost', 'localhostProfile' => 'profiles/audit.json' }
    )
  end

  it 'renders no seccomp profile when none is stated' do
    rendered = JSON.parse(Matsuri::Registry.pod('web').new.to_json)

    expect(rendered['spec']['securityContext']).to eq({})
  end

end
