package ph.pisoplan.app;
import java.time.*;

public final class Schedule {
    public static ZonedDateTime next(ZonedDateTime now, int day, String clock) {
        LocalTime time = LocalTime.parse(clock);
        YearMonth month = YearMonth.from(now);
        for (;;) {
            ZonedDateTime at = month.atDay(Math.min(day, month.lengthOfMonth()))
                    .atTime(time).atZone(now.getZone());
            if (at.isAfter(now)) return at;
            month = month.plusMonths(1);
        }
    }
}
