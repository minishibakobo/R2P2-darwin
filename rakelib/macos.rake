# macOS (Darwin) host-native build & run: the macos: namespace. Uses the main
# Rakefile's ROOT / PICORUBY_SRC / BUILD_DIR constants and its `setup` task.

def macos_config
  File.absolute_path(ENV["MRUBY_CONFIG"] || DEFAULT_HOST_CONFIG)
end

# The installed Homebrew OpenSSL. `brew --prefix` names the directory of a formula that is not installed, too.
def brew_openssl
  %w[openssl@4 openssl@3].map { |formula| `brew --prefix #{formula} 2>/dev/null`.strip }.find { |dir| !dir.empty? && File.directory?(dir) }
end

# The networking gembox finds ssl/crypto through LDFLAGS and CFLAGS.
def macos_build_env(cfg = macos_config)
  env = host_env(cfg)
  if (ssl = brew_openssl)
    env["LDFLAGS"] = [ENV["LDFLAGS"], "-L#{ssl}/lib"].compact.join(" ")
    env["CFLAGS"]  = [ENV["CFLAGS"],  "-I#{ssl}/include"].compact.join(" ")
  end
  env
end

def macos_bin(name, cfg = macos_config)
  File.join(host_build_root(cfg), "host", "bin", name)
end

namespace :macos do
  desc "Verify macOS host prerequisites (Xcode CLT, Homebrew OpenSSL, Swift)"
  task :check do
    ok = true
    if system("xcode-select", "-p", out: File::NULL, err: File::NULL)
      puts "Xcode CLT:  ok"
    else
      warn "Xcode CLT:  missing — run `xcode-select --install`"
      ok = false
    end
    if (ssl = brew_openssl)
      puts "OpenSSL:    #{ssl}"
    else
      warn "OpenSSL:    missing — run `brew install openssl@4` (networking gem links ssl/crypto)"
      ok = false
    end
    swift = `swift --version 2>/dev/null`.lines.first&.strip
    if swift.nil? || swift.empty?
      warn "Swift:      missing — install Xcode (needed for the picoruby-ble Darwin port)"
    else
      puts "Swift:      #{swift}"
    end
    abort "missing prerequisites" unless ok
  end

  desc "Host-native build of the fetched picoruby tree (./build/host, or ./build/<config>/host for another MRUBY_CONFIG)"
  task build: :setup do
    host_mruby_build(macos_build_env, macos_config)
  end

  desc "Build, then check that writing to a peer-closed TCP socket does not kill the picoruby runner"
  task test: :build do
    ruby File.join(ROOT, "mrbgems", "hal-socket-darwin", "test", "nosigpipe_test.rb"), macos_bin("picoruby")
  end

  desc "Run the r2p2 shell, or APP=path/to.rb on the picoruby runner"
  task :run do
    r2p2 = macos_bin("r2p2")
    pr   = macos_bin("picoruby")
    if (app = ENV["APP"])
      raise "Not built. Run `rake macos:build` first." unless File.executable?(pr)
      exec({}, pr, app)
    elsif File.executable?(r2p2)
      exec({}, r2p2)
    else
      raise "Not built (or this build has no r2p2 shell — try APP=path/to.rb)."
    end
  end

  desc "Build a single binary embedding APP=path/to/app.rb (NAME defaults to APP basename)"
  task single: :setup do
    app = ENV["APP"] or abort "APP=path/to/app.rb is required"
    abort "APP not found: #{app}" unless File.file?(app)
    name = (ENV["NAME"] || File.basename(app, ".rb")).downcase
    abort "NAME must match /\\A[a-z][a-z0-9_-]*\\z/ (got: #{name.inspect})" unless name =~ /\A[a-z][a-z0-9_-]*\z/

    staging = File.join(ROOT, "tmp", "single")
    gem_dir = File.join(staging, "picoruby-bin-#{name}")
    rm_rf staging
    mkdir_p File.join(gem_dir, "mrblib")
    mkdir_p File.join(gem_dir, "tools", name)

    File.write(File.join(gem_dir, "mrbgem.rake"), <<~MRBGEM)
      MRuby::Gem::Specification.new('picoruby-bin-#{name}') do |spec|
        spec.license = 'MIT'
        spec.author  = ''
        spec.summary = 'PicoRuby single-binary built by rake macos:single'

        spec.add_dependency 'picoruby-mruby'

        bin_name = '#{name}'
        build.bins << bin_name

        main_src = "\#{spec.dir}/tools/\#{bin_name}/\#{bin_name}.c"
        bin_obj  = objfile(main_src.pathmap("\#{build_dir}/tools/\#{bin_name}/%n"))

        file bin_obj => [main_src] do |t|
          build.cc.run t.name, main_src
        end

        file exefile("\#{build.build_dir}/bin/\#{bin_name}") => [bin_obj, build.libmruby_static] do |f|
          build.linker.run f.name, f.prerequisites
        end
      end
    MRBGEM

    cp app, File.join(gem_dir, "mrblib", "app.rb")

    File.write(File.join(gem_dir, "tools", name, "#{name}.c"), <<~C_MAIN)
      #include <stdio.h>
      #include <stdint.h>

      #if !defined(PICORB_PLATFORM_POSIX)
      #define PICORB_PLATFORM_POSIX 1
      #endif

      #include "picoruby.h"

      #ifndef HEAP_SIZE
      #define HEAP_SIZE (1024 * 2000)
      #endif

      static uint8_t vm_heap[HEAP_SIZE] __attribute__((aligned(16)));

      /* Defined in mruby-compiler (ccontext.c). */
      extern mrb_state *global_mrb;

      int main(int argc, char **argv) {
        (void)argc;
        mrb_state *vm = NULL;
        picorb_vm_init();
        mrb_close(vm);
        return 0;
      }
    C_MAIN

    single_cfg = File.join(ROOT, "build_config", "r2p2-picoruby-darwin-single.rb")
    env = macos_build_env(single_cfg).merge("R2P2_SINGLE_GEM_PATH" => gem_dir)
    sh env, "rake", chdir: PICORUBY_SRC

    puts ""
    puts "Single binary built: #{macos_bin(name, single_cfg)}"
  end
end
