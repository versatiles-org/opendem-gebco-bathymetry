#!/bin/sh

# stop at the first error
set -e;

# all paths are relative to the folder of this script
cd "$(dirname "$0")";

if [ ! -x "$(command -v curl)" ]; then
	echo "Please install curl:";
	echo "	brew install curl";
	exit 1;
fi;

if [ ! -x "$(command -v unzip)" ]; then
	echo "Please install unzip:";
	echo "	brew install unzip";
	exit 1;
fi;

if [ ! -x "$(command -v ogr2ogr)" ]; then
	echo "Please install ogr2ogr:";
	echo "	brew install gdal";
	exit 1;
fi;

if [ ! -x "$(command -v mapshaper)" ]; then
	echo "Please install mapshaper:";
	echo "	npm install -g mapshaper";
	exit 1;
fi;

if [ ! -x "$(command -v tippecanoe)" ]; then
	echo "Please install tippecanoe:";
	echo "	brew install tippecanoe";
	exit 1;
fi;

if [ ! -x "$(command -v versatiles)" ]; then
	echo "Please install versatiles:";
	echo "	brew tap versatiles-org/versatiles";
	echo "	brew trust versatiles-org/versatiles";
	echo "	brew install versatiles";
	exit 1;
fi;

if [ ! -x "$(command -v bun)" ]; then
	if [ ! -x "$(command -v node)" ]; then
		echo "Please install nodejs or bun:";
		echo "	brew install node@20";
		echo "or";
		echo "	brew install oven-sh/bun/bun";
		exit 1;
	else
		JSRUNTIME="node";
	fi;
else
	JSRUNTIME="bun";
fi;


# Every step writes to a temporary name and renames its output when it is complete,
# so that a rerun resumes after the last finished step.

# create tmpdir
if [ ! -d "./tmp" ]; then
	mkdir "./tmp";
fi;

if [ ! -f "./tmp/gebco_2021_polys.zip" ]; then
	echo "Downloading Bathymetry Polygons from OpenDEM";
	curl --fail --location -o "./tmp/gebco_2021_polys.partial.zip" "https://www.openmaps.online/bathymetry/gebco_2021_polys.zip";
	mv "./tmp/gebco_2021_polys.partial.zip" "./tmp/gebco_2021_polys.zip";
fi;

if [ ! -f "./tmp/gebco_2021_polys.done" ]; then
	echo "Extracting";
	unzip -o -d "./tmp/" "./tmp/gebco_2021_polys.zip";
	touch "./tmp/gebco_2021_polys.done";
fi;

# min_depth is the shallow edge of a depth range, in metres below sea level.
# All zoom levels use the same ranges, so that the colour of a place doesn't change when zooming.
# Each zoom level from 0 to 5 is simplified to a bit less than half a pixel (1 km at zoom 5).
# mapshaper runs out of memory when it writes GeoJSON of this size, so it writes shapefiles.
if [ ! -f "./tmp/polygons.done" ]; then
	echo "Merging and simplifying polygons";
	"$JSRUNTIME" "$(command -v mapshaper)" "./tmp/gebco_2021_polys.shp" -verbose \
		-each 'min_depth = [9000, 8000, 7000, 6000, 5000, 4000, 3000, 2000, 1500, 1000, 500, 200, 100, 50, 25].find(v => -amax >= v)' \
		-dissolve min_depth -o format=shapefile "./tmp/z10.shp" \
		-simplify 30% -o format=shapefile "./tmp/z6-9.shp" \
		-simplify interval=1000 -o format=shapefile "./tmp/z5.shp" \
		-simplify interval=2000 -o format=shapefile "./tmp/z4.shp" \
		-simplify interval=4000 -o format=shapefile "./tmp/z3.shp" \
		-simplify interval=8000 -o format=shapefile "./tmp/z2.shp" \
		-simplify interval=16000 -o format=shapefile "./tmp/z1.shp" \
		-simplify interval=32000 -o format=shapefile "./tmp/z0.shp";
	touch "./tmp/polygons.done";
fi;

echo "Generating Vector Tiles";
for ZOOM in 0 1 2 3 4 5 6-9 10; do
	if [ ! -f "./tmp/z$ZOOM.mbtiles" ]; then
		rm -f "./tmp/z$ZOOM.geojson";
		ogr2ogr -f GeoJSON "./tmp/z$ZOOM.geojson" "./tmp/z$ZOOM.shp";
		tippecanoe --force -Z "${ZOOM%-*}" -z "${ZOOM#*-}" -l "bathymetry" -M 100000 --include min_depth -o "./tmp/z$ZOOM.partial.mbtiles" "./tmp/z$ZOOM.geojson";
		mv "./tmp/z$ZOOM.partial.mbtiles" "./tmp/z$ZOOM.mbtiles";
	fi;
done;

if [ ! -f "./bathymetry-vector.versatiles" ]; then
	echo "Creating Versatiles Container";
	rm -f "./tmp/bathymetry-vector.partial.versatiles";
	versatiles convert "./bathymetry.vpl" "./tmp/bathymetry-vector.partial.versatiles";
	mv "./tmp/bathymetry-vector.partial.versatiles" "./bathymetry-vector.versatiles";
fi;

# echo "Cleaning Up";
# rm -rf tmp;
