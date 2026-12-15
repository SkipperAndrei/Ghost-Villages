import { Component, inject } from '@angular/core';
import { AuthService } from '../../core/services/auth.service';

@Component({
  selector: 'app-map',
  standalone: true,
  template: `
    <div style="padding: 1rem; display: flex; justify-content: space-between; align-items: center;">
      <span>Autentificat ca: <strong>{{ auth.currentUser()?.email }}</strong></span>
      <button (click)="auth.logout()">Deconectare</button>
    </div>
    <p style="padding: 0 1rem;">Aici va fi încărcată harta ArcGIS.</p>
  `
})
export class MapComponent {
  readonly auth = inject(AuthService);
}