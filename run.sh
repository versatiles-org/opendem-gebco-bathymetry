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

if [ ! -f "./tmp/bathymetry.geojson" ]; then
	echo "Extracting";
	unzip -o -d "./tmp/" "./tmp/gebco_2021_polys.zip";

	echo "Converting Shapefile to GeoJSON";
	rm -f "./tmp/bathymetry.partial.geojson";
	ogr2ogr -f GeoJSON -sql "SELECT CAST(amax AS INTEGER) as mindepth FROM gebco_2021_polys WHERE amax < 0" "./tmp/bathymetry.partial.geojson" "./tmp/gebco_2021_polys.shp";
	mv "./tmp/bathymetry.partial.geojson" "./tmp/bathymetry.geojson";
fi;

# mapshaper struggles to JSON.stringify() the data to produce GeoJSON
# because node tries to write the string to the heap and runs out of memory
# so we write to a shapefile instead
if [ ! -f "./tmp/bathymetry-low.geojson" ]; then
	echo "Creating reduced version for low zoom";
	"$JSRUNTIME" `which mapshaper` "./tmp/bathymetry.geojson" -verbose -each 'mindepth = mindepth > 0 ? 1 : mindepth > -100 ? 0 : mindepth > -500 ? -100 : mindepth > -1000 ? -500 : mindepth > -2000 ? -1000 : mindepth > -4000 ? -2000 : mindepth > -6000 ? -4000 : mindepth > -8000 ? -6000 : -8000' -dissolve 'fields=mindepth' -simplify 30% -o 'format=shapefile' 'tmp/bathymetry-low.shp';
	rm -f "./tmp/bathymetry-low.partial.geojson";
	ogr2ogr -f GeoJSON "./tmp/bathymetry-low.partial.geojson" "./tmp/bathymetry-low.shp";
	mv "./tmp/bathymetry-low.partial.geojson" "./tmp/bathymetry-low.geojson";
fi;
if [ ! -f "./tmp/bathymetry-medium.geojson" ]; then
	echo "Creating reduced version for medium zoom";
	"$JSRUNTIME" `which mapshaper` "./tmp/bathymetry.geojson" -verbose -each 'mindepth = mindepth > 0 ? 1 : mindepth > -50 ? 0 : mindepth > -100 ? -50 : mindepth > -200 ? -100 : mindepth > -500 ? -200 : mindepth > -1000 ? -500 : mindepth > -1500 ? -1000 : mindepth > -2000 ? -1500 : mindepth > -3000 ? -2000 : mindepth > -4000 ? -3000 : mindepth > -5000 ? -4000 : mindepth > -6000 ? -5000 : mindepth > -7000 ? -6000 : mindepth > -8000 ? -7000 : mindepth > -9000 ? -8000 : -9000' -dissolve 'fields=mindepth' -simplify 30% -o 'format=shapefile' 'tmp/bathymetry-medium.shp';
	rm -f "./tmp/bathymetry-medium.partial.geojson";
	ogr2ogr -f GeoJSON "./tmp/bathymetry-medium.partial.geojson" "./tmp/bathymetry-medium.shp";
	mv "./tmp/bathymetry-medium.partial.geojson" "./tmp/bathymetry-medium.geojson";
fi;

echo "Generating Vector Tiles";
if [ ! -f "./tmp/bathymetry-low.mbtiles" ]; then
	tippecanoe --force -Z 0 -z 5 -l "bathymetry" -M 100000 --include mindepth -o "./tmp/bathymetry-low.partial.mbtiles" "./tmp/bathymetry-low.geojson";
	mv "./tmp/bathymetry-low.partial.mbtiles" "./tmp/bathymetry-low.mbtiles";
fi;
if [ ! -f "./tmp/bathymetry-medium.mbtiles" ]; then
	tippecanoe --force -Z 6 -z 9 -l "bathymetry" -M 100000 --include mindepth -o "./tmp/bathymetry-medium.partial.mbtiles" "./tmp/bathymetry-medium.geojson";
	mv "./tmp/bathymetry-medium.partial.mbtiles" "./tmp/bathymetry-medium.mbtiles";
fi;
if [ ! -f "./tmp/bathymetry-high.mbtiles" ]; then
	tippecanoe --force -Z 10 -z 10 -l "bathymetry" -M 100000 --include mindepth -o "./tmp/bathymetry-high.partial.mbtiles" "./tmp/bathymetry.geojson";
	mv "./tmp/bathymetry-high.partial.mbtiles" "./tmp/bathymetry-high.mbtiles";
fi;

if [ ! -f "./bathymetry-vector.versatiles" ]; then
	echo "Creating Versatiles Container";
	rm -f "./tmp/bathymetry-vector.partial.versatiles";
	versatiles convert "./bathymetry.vpl" "./tmp/bathymetry-vector.partial.versatiles";
	mv "./tmp/bathymetry-vector.partial.versatiles" "./bathymetry-vector.versatiles";
fi;

# echo "Cleaning Up";
# rm -rf tmp;
