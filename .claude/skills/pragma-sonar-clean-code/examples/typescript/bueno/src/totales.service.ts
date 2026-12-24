import { Injectable } from '@angular/core';

const FACTOR_BASE = 10;

interface Operandos {
  readonly base: number;
  readonly incremento: number;
}

// Ejemplo BUENO: respeta los umbrales del perfil Sonar way - IngSW.
@Injectable({ providedIn: 'root' })
export class TotalesService {
  calcularTotal(operandos: Operandos): number {
    return operandos.base + operandos.incremento;
  }

  sumarTodo(valores: readonly number[]): number {
    return valores.reduce((acumulado, valor) => acumulado + valor, 0);
  }

  convertir(codigo: string): number {
    const tabla: Record<string, number> = { C1: 1, C2: 2, C3: 3 };
    return (tabla[codigo] ?? 0) * FACTOR_BASE;
  }
}
