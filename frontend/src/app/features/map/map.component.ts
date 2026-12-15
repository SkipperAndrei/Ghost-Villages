import { Component, ElementRef, OnDestroy, OnInit, ViewChild, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import Map from '@arcgis/core/Map';
import MapView from '@arcgis/core/views/MapView';
import GeoJSONLayer from '@arcgis/core/layers/GeoJSONLayer';
import UniqueValueRenderer from '@arcgis/core/renderers/UniqueValueRenderer';
import SimpleMarkerSymbol from '@arcgis/core/symbols/SimpleMarkerSymbol';
import { AuthService } from '../../core/services/auth.service';
import { OBIECTIVE_URL, ROMANIA_CENTER, ROMANIA_ZOOM, TIPURI, TipObiectiv } from './map.config';

@Component({
  selector: 'app-map',
  standalone: true,
  imports: [RouterLink],
  templateUrl: './map.component.html',
  styleUrl: './map.component.scss'
})
export class MapComponent implements OnInit, OnDestroy {
  readonly auth = inject(AuthService);
  readonly tipuri = TIPURI;

  @ViewChild('mapDiv', { static: true }) private mapDiv!: ElementRef<HTMLDivElement>;

  // Tipurile bifate în panoul de filtre (inițial toate).
  readonly selected = signal<Set<TipObiectiv>>(new Set(TIPURI.map((t) => t.value)));

  // Condiția de filtrare pentru layer, ex.: tip IN ('sat','conac').
  // Dacă nu e bifat nimic, "1=0" nu returnează niciun punct.
  private readonly filterExpression = computed(() => {
    const tipuri = [...this.selected()];
    return tipuri.length ? `tip IN (${tipuri.map((t) => `'${t}'`).join(',')})` : '1=0';
  });

  private view?: MapView;
  private layer?: GeoJSONLayer;

  ngOnInit(): void {
    this.layer = this.createLayer();

    this.view = new MapView({
      container: this.mapDiv.nativeElement,
      // "osm" nu cere cheie API; basemap-urile "arcgis/..." cer.
      map: new Map({ basemap: 'osm', layers: [this.layer] }),
      center: ROMANIA_CENTER,
      zoom: ROMANIA_ZOOM
    });
  }

  toggle(tip: TipObiectiv): void {
    const next = new Set(this.selected());
    next.has(tip) ? next.delete(tip) : next.add(tip);
    this.selected.set(next);

    if (this.layer) {
      this.layer.definitionExpression = this.filterExpression();
    }
  }

  ngOnDestroy(): void {
    this.view?.destroy();
  }

  private createLayer(): GeoJSONLayer {
    return new GeoJSONLayer({
      url: OBIECTIVE_URL,
      title: 'Obiective',
      outFields: ['*'],
      renderer: new UniqueValueRenderer({
        field: 'tip',
        uniqueValueInfos: TIPURI.map((t) => ({
          value: t.value,
          label: t.label,
          symbol: new SimpleMarkerSymbol({
            color: t.color,
            size: 12,
            outline: { color: 'white', width: 1.5 }
          })
        }))
      }),
      popupTemplate: {
        title: '{nume}',
        content: '<b>Tip:</b> {tip}<br><b>Județ:</b> {judet}<br><br>{stare_actuala}'
      }
    });
  }
}