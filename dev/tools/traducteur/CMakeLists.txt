cmake_minimum_required(VERSION 3.5)
project(mscumm_mt CXX C)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
# Sources Bergamot préparées par preparer.sh.
set(BERGAMOT "$ENV{HOME}/Modèles IA/Bergamot-en-fr/bergamot-translator" CACHE PATH "Sources Bergamot")
add_subdirectory("${BERGAMOT}" bergamot EXCLUDE_FROM_ALL)
add_library(mscumm_mt SHARED mscumm_mt.cpp)
target_include_directories(mscumm_mt PRIVATE "${BERGAMOT}/src" "${BERGAMOT}/3rd_party/marian-dev/src"
  "${BERGAMOT}/3rd_party/marian-dev/src/3rd_party" "${BERGAMOT}/3rd_party/ssplit-cpp/src"
  "${CMAKE_CURRENT_BINARY_DIR}/bergamot/src/translator")
target_link_libraries(mscumm_mt PRIVATE bergamot-translator)
