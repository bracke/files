--  The revisions CI, and the packages it makes, build the sibling projects at
--  (the clone_at lines of the CI workflow), against the newest pushed ones.
package Sibling_Pins is

   --  How a comparison went.
   --
   --  @field Compared Projects compared.
   --  @field Outdated Those CI builds at a revision that is not the newest.
   --  @field Unanswered Projects that could not be compared: no checkout, one
   --    that follows no branch, or no answer from its remote.
   type Outcome is record
      Compared   : Natural := 0;
      Outdated   : Natural := 0;
      Unanswered : Natural := 0;
   end record;

   --  Print the projects whose revision is behind the newest pushed one of the
   --  branch their checkout beside this repository follows, fetched first.
   --  Commits not pushed yet are named, but make no revision outdated: CI
   --  could not fetch them.
   --
   --  @param Root This repository's folder.
   --  @return How many were compared, and what came of it.
   function Report (Root : String) return Outcome;

end Sibling_Pins;
