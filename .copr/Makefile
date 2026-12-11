# COPR "make srpm" entry point (https://docs.pagure.org/copr.copr/user_documentation.html#make-srpm).
# COPR runs this with network access in a Fedora chroot, checked out at the
# commit being built: vendor the crates and write the source RPM to $(outdir).
# The spec's Version is set from the workspace Cargo.toml, so it cannot fall
# behind a release.
outdir ?= $(CURDIR)/dist/srpm
version = $(shell sed -n 's/^version = "\(.*\)"$$/\1/p' Cargo.toml | head -n 1)

srpm:
	dnf -y install cargo git rpm-build
	git config --global --add safe.directory '*'
	packaging/vendor-tarball.sh
	sed 's/^Version:.*/Version:        $(version)/' packaging/rpm/blessh.spec > dist/src/blessh.spec
	rpmbuild -bs --define "_sourcedir $(CURDIR)/dist/src" \
	    --define "_srcrpmdir $(outdir)" dist/src/blessh.spec
