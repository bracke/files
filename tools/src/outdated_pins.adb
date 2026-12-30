with Ada.Command_Line;

with Sibling_Pins;
with Tool_Paths;

--  Lists the sibling projects CI builds at a revision that is no longer the
--  newest pushed one (Sibling_Pins). Fails when there is one, or when a
--  project cannot be compared. Run via tools/bin/outdated_pins.
procedure Outdated_Pins is
   Found : constant Sibling_Pins.Outcome := Sibling_Pins.Report (Tool_Paths.Project_Root);
begin
   if Found.Compared = 0 or else Found.Outdated > 0 or else Found.Unanswered > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Outdated_Pins;
