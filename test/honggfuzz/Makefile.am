EXTRA_DIST = README.md

if HONGGFUZZ
# Keep the wrapper selected when Automake substitutes the project compiler.
override CXX = $(HONGGFUZZ_CXX) -std=c++17
noinst_PROGRAMS = modsecurity_honggfuzz

modsecurity_honggfuzz_SOURCES = \
	transformations.cc \
	../../src/actions/transformations/remove_nulls.cc \
	../../src/actions/transformations/trim.cc

modsecurity_honggfuzz_CPPFLAGS = \
	-I$(top_srcdir)/headers \
	-I$(top_srcdir)/src

modsecurity_honggfuzz_LDADD = $(top_builddir)/src/libmodsecurity.la
endif
