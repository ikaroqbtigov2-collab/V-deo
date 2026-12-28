FROM ubuntu:24.04 AS build
RUN apt-get update && apt-get install -y --no-install-recommends mono-mcs
COPY . /src
WORKDIR /src
RUN mcs -out:PixelServer.exe -optimize+ -r:System.dll -r:System.Core.dll Program.cs src/*.cs

FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends mono-runtime libmono-system4.0-cil libmono-system-core4.0-cil && rm -rf /var/lib/apt/lists/* && useradd -m jogo
COPY --from=build /src/PixelServer.exe /app/PixelServer.exe
USER jogo
ENV LANG=C.UTF-8 MONO_GC_PARAMS=max-heap-size=300m
CMD ["mono", "/app/PixelServer.exe", "--web", "--dados", "/tmp/dados"]
