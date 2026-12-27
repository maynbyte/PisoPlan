import java.time.*;
import ph.pisoplan.app.Schedule;
public class ScheduleTest {
 static void check(String now,int day,String time,String result) {
    ZoneId zone=ZoneId.of("Asia/Manila");
    ZonedDateTime n=LocalDateTime.parse(now).atZone(zone);
    ZonedDateTime expected=LocalDateTime.parse(result).atZone(zone);
    if(!Schedule.next(n,day,time).equals(expected)) throw new AssertionError(result);
 }
 public static void main(String[] ignored) {
    check("2026-01-31T09:00",31,"09:00","2026-02-28T09:00");
    check("2026-02-28T09:01",31,"09:00","2026-03-31T09:00");
    check("2028-02-01T15:31",31,"10:02","2028-02-29T10:02");
    check("2026-12-31T20:00",1,"08:00","2027-01-01T08:00");
    check("2026-12-27T10:00",27,"10:01","2026-12-27T10:01");
    check("2026-12-27T10:02",27,"10:01","2027-01-27T10:01");
    System.out.println("Six scheduling tests passed");
 }
}
