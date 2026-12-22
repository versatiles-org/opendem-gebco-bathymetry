# OpenDEM GEBCO Bathymetry

![OpenDEM GEBCO Bathymetry Layer on a map](./screenshot.png)

> *This is very much experimental at this stage. Things might change without notice. Do not use in production*

Convert [Bathymetry Shapefiles from OpenDEM](https://www.opendem.info/download_bathymetry.html) to Vectortiles in a [Versatiles Container](https://versatiles.org/).

## Depths

The layer `bathymetry` contains one polygon class per depth range. The attribute `min_depth` is the shallow edge of the range in metres below sea level, as a positive number. The deep edge is the next value in the list:

25, 50, 100, 200, 500, 1000, 1500, 2000, 3000, 4000, 5000, 6000, 7000, 8000, 9000

For example, `min_depth: 3000` covers depths from 3000 to 4000 m. All zoom levels use the same ranges, so the colour of a place doesn't change when zooming. The source data has no polygons for depths of less than 25 m.

## Run

`sh run.sh`

It writes `bathymetry-vector.versatiles`. To publish it as the dataset `bathymetry-vector` on [download.versatiles.org](https://download.versatiles.org/), put it on the Storage Box as `download/bathymetry-vector/bathymetry-vector.versatiles`, as described in "Publishing a new release" in the [download.versatiles.org runbook](https://github.com/versatiles-org/download.versatiles.org/blob/main/docs/runbook.md#publishing-a-new-release).

## Requirements

* `curl`
* `unzip`
* `gdal`
* `node` or `bun`
* `tippecanoe`
* `mapshaper`
* `versatiles`

## Style application

Example:

``` js
{
	"id": "bathymetry-vector",
	"type": "fill",
	"source": "bathymetry-vector",
	"source-layer": "bathymetry",
	"layout": {
		"visibility": "visible"
	},
	"paint": {
		"fill-opacity": 1,
		"fill-antialias": false,
		"fill-color": ["step", ["get", "min_depth"],
			"#0097d6",
			25, "#0084bd",
			50, "#0181ba",
			100, "#017fb6",
			200, "#027cb3",
			500, "#0276ac",
			1000, "#0371a5",
			1500, "#036c9e",
			2000, "#036797",
			3000, "#036191",
			4000, "#035c8a",
			5000, "#025783",
			6000, "#02527d",
			7000, "#014d76",
			8000, "#014870",
			9000, "#004369"
		]
	}
}
```
