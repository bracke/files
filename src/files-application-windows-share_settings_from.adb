with Files.Application.Settings_Sharing;
separate (Files.Application.Windows)
   procedure Share_Settings_From
     (Runtime_Windows : in out Runtime_Window_Vectors.Vector;
      Index           : Positive;
      From            : Positive := Positive'First;
      All_Closing     : Boolean := False)
   is
      function Revision (Runtimes : Runtime_Window_Vectors.Vector; Window : Positive) return Natural is
        (Files.Model.Settings_Revision (Runtimes (Window).Model));

      function Synced_Revision (Runtimes : Runtime_Window_Vectors.Vector; Window : Positive) return Natural is
        (Runtimes (Window).Synced_Settings_Revision);

      procedure Mark_Synced
        (Runtimes    : in out Runtime_Window_Vectors.Vector;
         Window      : Positive;
         At_Revision : Natural) is
      begin
         Runtimes (Window).Synced_Settings_Revision := At_Revision;
      end Mark_Synced;

      --  A window about to close: released already, or asked to close.
      function Closing (Runtime : Runtime_Window) return Boolean is
        (Runtime.Handle = null
         or else not Glfw.Windows.Initialized (As_Window (Runtime.Handle))
         or else Glfw.Windows.Should_Close (As_Window (Runtime.Handle)));

      procedure Adopt
        (Runtimes : in out Runtime_Window_Vectors.Vector;
         Target   : Positive;
         Source   : Positive) is
      begin
         Files.Application.Settings_Sharing.Adopt_Window
           (Model             => Runtimes (Target).Model,
            Settings          => Runtimes (Target).Settings,
            Shared            => Runtimes (Source).Settings,
            Frame_Cache_Valid => Runtimes (Target).Frame_Cache_Valid,
            Closing           => All_Closing or else Closing (Runtimes (Target)));
         --  The overlays show settings too (a shortcut's keys, rebound in
         --  the source window): built again, not kept from before.
         Runtimes (Target).Palette_Overlay_Built := False;
         Runtimes (Target).Settings_Overlay_Built := False;
      end Adopt;

      procedure Share is new Files.Application.Settings_Sharing.Share_From
        (Window_Set      => Runtime_Window_Vectors.Vector,
         Revision        => Revision,
         Synced_Revision => Synced_Revision,
         Mark_Synced     => Mark_Synced,
         Adopt           => Adopt);
   begin
      Share (Runtime_Windows, Positive'Max (From, Runtime_Windows.First_Index), Runtime_Windows.Last_Index, Index);
   end Share_Settings_From;
