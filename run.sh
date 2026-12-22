#!/bin/sh

if [ ! -x "$(command -v curl)" ]; then
	echo "Please install curl:";
	echo "	brew install curl";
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
		echo "	brew install brew install node@20";
		echo "or";
		echo "	brew install oven-sh/bun/bun";
		exit 1;
	else
		JSRUNTME="node";
	fi;
else
	JSRUNTME="bun";
fi;


# create tmpdir
if [ ! -d "./tmp" ]; then
	mkdir "./tmp";
fi;

if [ ! -f "./tmp/gebco_2021_polys.zip" ]; then
	echo "Downloading Bathymetry Polygons from OpenDEM";
	curl -o "./tmp/gebco_2021_polys.zip" "https://www.openmaps.online/bathymetry/gebco_2021_polys.zip";
fi;

if [ ! -f "./tmp/gebco_2021_polys.shp" ]; then
	echo "Extracting";
	unzip -d "./tmp/" "./tmp/gebco_2021_polys.zip";
fi;

if [ ! -f "./tmp/bathymetry.geojson" ]; then
	echo "Converting Shapefile to GeoJSON";
	ogr2ogr -f GeoJSON -sql "SELECT CAST(amax AS INTEGER) as mindepth FROM gebco_2021_polys WHERE amax < 0" "./tmp/bathymetry.geojson" "./tmp/gebco_2021_polys.shp";
fi;

# mapshaper struggles to JSON.stringify() the data to produce GeoJSON
# because node tries to write the string to the heap and runs out of memory
# so we write to a shapefile instead
if [ ! -f "tmp/bathymetry-low.shp" ]; then
	echo "Creating reduced version for low zoom";
	"$JSRUNTME" `which mapshaper` "./tmp/bathymetry.geojson" -verbose -each 'mindepth = mindepth > 0 ? 1 : mindepth > -100 ? 0 : mindepth > -500 ? -100 : mindepth > -1000 ? -500 : mindepth > -2000 ? -1000 : mindepth > -4000 ? -2000 : mindepth > -6000 ? -4000 : mindepth > -8000 ? -6000 : -8000' -dissolve 'fields=mindepth' -simplify 30% -o 'format=shapefile' 'tmp/bathymetry-low.shp';
	ogr2ogr -f GeoJSON "./tmp/bathymetry-low.geojson" "./tmp/bathymetry-low.shp";
fi;
if [ ! -f "tmp/bathymetry-medium.shp" ]; then
	echo "Creating reduced version for medium zoom";
	"$JSRUNTME" `which mapshaper` "./tmp/bathymetry.geojson" -verbose -each 'mindepth = mindepth > 0 ? 1 : mindepth > -50 ? 0 : mindepth > -100 ? -50 : mindepth > -200 ? -100 : mindepth > -500 ? -100 : mindepth > -1000 ? -500 : mindepth > -1500 ? -1000 : mindepth > -2000 ? -1500 : mindepth > -3000 ? -2000 : mindepth > -4000 ? -3000 : mindepth > -5000 ? -4000 : mindepth > -6000 ? -5000 : mindepth > -7000 ? -6000 : mindepth > -8000 ? -7000 : mindepth > -9000 ? -8000 : -9000' -dissolve 'fields=mindepth' -simplify 30% -o 'format=shapefile' 'tmp/bathymetry-medium.shp';
	ogr2ogr -f GeoJSON "./tmp/bathymetry-medium.geojson" "./tmp/bathymetry-medium.shp";
fi;

echo "Generating Vector Tiles";
if [ ! -f "./tmp/bathymetry-low.mbtiles" ]; then tippecanoe -Z 0 -z 5 -l "bathymetry" -M 100000 --include mindepth -o "./tmp/bathymetry-low.mbtiles" "./tmp/bathymetry-low.geojson"; fi;
if [ ! -f "./tmp/bathymetry-medium.mbtiles" ]; then tippecanoe -Z 6 -z 9 -l "bathymetry" -M 100000 --include mindepth -o "./tmp/bathymetry-medium.mbtiles" "./tmp/bathymetry-medium.geojson"; fi;
if [ ! -f "./tmp/bathymetry-high.mbtiles" ]; then tippecanoe -Z 10 -z 10 -l "bathymetry" -M 100000 --include mindepth -o "./tmp/bathymetry-high.mbtiles" "./tmp/bathymetry.geojson"; fi;

if [ ! -f "./bathymetry-vector.versatiles" ]; then
	echo "Creating Versatiles Container";
	versatiles convert "./bathymetry.vpl" "./bathymetry-vector.versatiles"
fi;

# echo "Cleaning Up";
# rm -rf tmp;
