# The first data a new server starts with. Only this recipe is public: the
# dumps are added at build time on a developer's machine and the image is
# pushed to the organization's private registry.
#
#   ./build.sh    (dumps the current databases and pushes hakim-seed:latest)

FROM pgvector/pgvector:pg18
COPY seed.sh /seed/seed.sh
COPY clinical.dump web.dump /seed/
ENTRYPOINT ["sh", "/seed/seed.sh"]
