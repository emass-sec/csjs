# Throwaway wrapper: adds strace to the unmodified server image so the server
# can be traced locally. Not part of the product image. Local Docker only.
FROM csjs-feasibility-server:base
USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends strace \
    && rm -rf /var/lib/apt/lists/*
USER csjs
