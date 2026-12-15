import { Component, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';

@Component({
  selector: 'app-map',
  standalone: true,
  imports: [RouterLink],
  template: `
    <header style="padding: 0.75rem 1rem; display: flex; justify-content: space-between; align-items: center; background: #1e293b; color: #f8fafc;">
      <span><strong>Ghost Villages</strong></span>

      @if (auth.isAuthenticated()) {
        <div style="display: flex; align-items: center; gap: 1rem;">
          <span>{{ auth.currentUser()?.email }} ({{ auth.currentUser()?.role }})</span>
          <button (click)="auth.logout()">Logout</button>
        </div>
      } @else {
        <div style="display: flex; align-items: center; gap: 1rem;">
          <span>Viewing as <strong>Guest</strong></span>
          <a routerLink="/login" style="color: #60a5fa;">Sign in</a>
          <a routerLink="/register" style="color: #60a5fa;">Register</a>
        </div>
      }
    </header>
    <p style="padding: 1rem;">Aici va fi încărcată harta ArcGIS.</p>
  `
})
export class MapComponent {
  readonly auth = inject(AuthService);
}