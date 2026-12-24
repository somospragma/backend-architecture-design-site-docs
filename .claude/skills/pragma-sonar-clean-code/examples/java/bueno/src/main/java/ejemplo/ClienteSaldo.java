package ejemplo;

import java.time.Duration;
import java.util.Objects;
import reactor.core.publisher.Mono;

/** Ejemplo BUENO: respeta los umbrales y no usa APIs prohibidas. */
public class ClienteSaldo {

    private static final String ESTADO_NO_DISPONIBLE = "ESTADO_NO_DISPONIBLE";
    private static final Duration ESPERA = Duration.ofMillis(500);

    private final SaldoGateway gateway;

    public ClienteSaldo(SaldoGateway gateway) {
        this.gateway = Objects.requireNonNull(gateway);
    }

    public Mono<String> consultarSaldo(ConsultaSaldo consulta) {
        return Mono.justOrEmpty(consulta.cuenta())
                .delayElement(ESPERA)
                .flatMap(gateway::obtener)
                .defaultIfEmpty(ESTADO_NO_DISPONIBLE);
    }

    /** Puerto de salida. */
    public interface SaldoGateway {
        Mono<String> obtener(String cuenta);
    }

    /** Agrupa los parametros de la consulta en un objeto de dominio. */
    public record ConsultaSaldo(String cuenta, String tipo, String canal, String moneda) { }
}
