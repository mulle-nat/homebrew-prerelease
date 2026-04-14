class MulleClangProject < Formula
  desc "Objective-C compiler for the mulle-kybernetik runtime"
  homepage "https://github.com/mulle-cc/mulle-clang-project"
  license "BSD-3-Clause"
  version "22.1.2.2"
#  revision 1
  head "https://github.com/mulle-cc/mulle-clang-project.git", branch: "mulle/22.1.2"

#
# MEMO:
#    0. Replace 22.1.2.0 with x.0.0.0 your version number (and check vendor)
#    1. Create a release on github
#    2. Download the tar.gz file from github like so
#       `curl -O -L "https://github.com/mulle-cc/mulle-clang-project/archive/22.1.2.2.tar.gz"`
#    3. Run shasum over it `shasum -a 256 -b 22.1.2.2.tar.gz`
#    4. Remove bottle urls
#
  url "https://github.com/mulle-cc/mulle-clang-project/archive/refs/tags/22.1.2.2.tar.gz"
  sha256 "ff8e3251683f477defcea2cea171d407db0ca28fbc3e38bc71eb6e3f198ff1ec"

  def vendor
    "mulle-clang 22.1.2.2 (runtime-load-version: 19)"
  end

#
# MEMO:
#    For each OS X version, create bottles with:
#
#    `brew uninstall mulle-kybernetik/software/mulle-clang-project`
#    `brew install --formula --build-bottle mulle-clang-project.rb`
# Now it gets retarded:
#    `brew tap-new mulle-kybernetik/software`
#    `cp mulle-clang-project.rb /usr/local/Homebrew/Library/Taps/mulle-kybernetik/homebrew-software/Formula/`
#    `brew bottle mulle-kybernetik/software/mulle-clang-project`
#    `mv ./mulle-clang-project--22.1.2.0.sequoia.bottle.tar.gz  ./mulle-clang-project-22.1.2.0.sequoia.bottle.tar.gz`
#
#     scp -i ~/.ssh/id_rsa_hetzner_pw \
#            ./mulle-clang-22.1.2.0.bigsur.bottle.tar.gz \
#            codeon@www262.your-server.de:public_html/_site/bottles/
#
  bottle do
    sha256 cellar: :any, sequoia: "171a8abc412b98322cac065df7ac94504cf2f96dc39200551c934e97c65004b7"
  end

#
# MEMO:
#    Change llvm to proper version
#
  # depends_on 'llvm@9'  => :build
  depends_on 'cmake'   => :build
  depends_on 'ninja'   => :build 
  #
  # homebrew llvm is built with polly, but cmake doesn't pick it up
  # for some reason
  # DOESN'T WORK ANYMORE, presumably because LLVM builds cmake itself
  #
  # def install
  #   if "#{vendor}".empty?
  #     raise "vendor is empty"
  #   end

  #  compiler_rt: patched for macOS 15 SDK (dyldHdr -> localDyldHdr)
  def install
    # Patch compiler-rt for macOS 15 SDK: dyldHdr conflicts with new dyld_hdr symbol
    inreplace "compiler-rt/lib/sanitizer_common/sanitizer_procmaps_mac.cpp" do |s|
      s.gsub! "__block mach_header *dyldHdr", "__block mach_header *localDyldHdr"
      s.gsub! "dyldHdr = hdr",               "localDyldHdr = hdr"
      s.gsub! "return dyldHdr",              "return localDyldHdr"
    end

    mkdir "build" do
      args = std_cmake_args
      args << '-DLLVM_BUILD_LLVM_DYLIB=ON'
      # compiler-rt is in PROJECTS (not RUNTIMES) intentionally.
      # LLVM_ENABLE_RUNTIMES builds runtimes with the *just-built* compiler (mulle-clang),
      # which lacks -fblocks support on macOS 15, causing sanitizer_procmaps_mac.cpp to fail.
      # LLVM_ENABLE_PROJECTS builds compiler-rt with the *host* compiler (system clang),
      # which supports blocks and the full macOS 15 SDK correctly.
      args << "-DLLVM_ENABLE_PROJECTS=clang;clang-tools-extra;compiler-rt"
      # Only build compiler-rt for host arch: cross-compiling arm64 builtins on x86_64
      # passes -march=westmere (host CPU) to arm64 target and fails.
      # Restrict compiler-rt to x86_64 only - macOS SDK also reports arm64 as supported
      # but cross-compiling arm64 builtins on x86_64 passes -march=westmere and fails.
      args << "-DDARWIN_osx_ARCHS=x86_64"
      args << "-DDARWIN_osx_BUILTIN_ARCHS=x86_64"
      args << "-DCMAKE_OSX_DEPLOYMENT_TARGET=14.0"
      args << '-DLLVM_LINK_LLVM_DYLIB=ON'
      args << '-DLLVM_PARALLEL_LINK_JOBS=4'
      args << '-DCMAKE_BUILD_TYPE=Release'
      args << '-DCLANG_VENDOR=mulle' 
      args << "-DCMAKE_SHARED_LINKER_FLAGHS=''-Wl,--reduce-memory-overheads'"
      args << "-DCMAKE_EXE_LINKER_FLAGHS='-Wl,--reduce-memory-overheads'"
      args << '-DCMAKE_INSTALL_MESSAGE=LAZY'
      args << "-DCMAKE_INSTALL_PREFIX='#{prefix}/root'"
      args << '../llvm'
  
      system "cmake", "-G", "Ninja", *args
      system "ninja", "install"
    end
    bin.install_symlink "#{prefix}/root/bin/clang" => "mulle-clang"
    bin.install_symlink "#{prefix}/root/bin/nm" => "mulle-nm"
    bin.install_symlink "#{prefix}/root/bin/scan-build" => "mulle-scan-build"
  end

  def caveats
    str = <<~EOS
    To use mulle-clang inside homebrew formulae, you need a shim.
    See:
       https://github.com/mulle-kybernetik/mulle-clang-homebrew
    EOS
    str
  end

  test do
    system "#{bin}/mulle-clang", "--help"
  end
end
