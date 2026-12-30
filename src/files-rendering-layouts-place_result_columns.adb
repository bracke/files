separate (Files.Rendering.Layouts)
   procedure Place_Result_Columns
     (Snapshot    : View_Snapshot;
      Line_Height : Positive;
      Columns     : in out Detail_Column_Geometry_Array;
      Folder      : out Detail_Column_Geometry;
      Found       : out Detail_Column_Geometry)
   is
      use type Files.UI_Types.Search_Scope;
      Name     : Detail_Column_Geometry renames Columns (Files.Preference_Types.Name_Column);
      --  The narrowest the name and these columns are worth showing at.
      Least    : constant Natural := Guikit.Layout.Saturating_Multiply (Line_Height, 6);
      Room     : constant Natural := Name.Width;
      In_Files : constant Boolean := Snapshot.Search_Scope = Files.UI_Types.Search_Contents;

      --  Take Share of the name's room, off its end, for Column.
      procedure Take (Column : out Detail_Column_Geometry; Share : Natural) is
         Width : constant Natural := Natural'Max (Least, Share);
      begin
         Column := (others => <>);
         if Name.Width >= Guikit.Layout.Saturating_Add (Width, Least) then
            Name.Width := Name.Width - Width;
            Column := (Visible => True, X => Name.X + Name.Width, Width => Width);
         end if;
      end Take;
   begin
      Folder := (others => <>);
      Found := (others => <>);
      if Snapshot.Search_Results_Active then
         if In_Files then
            Take (Found, Room / 5 * 2);
         end if;
         Take (Folder, (if In_Files then Room / 4 else Room / 5 * 2));
      end if;
   end Place_Result_Columns;
