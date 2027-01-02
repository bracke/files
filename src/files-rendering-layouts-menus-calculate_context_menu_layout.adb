separate (Files.Rendering.Layouts.Menus)
   function Calculate_Context_Menu_Layout
     (Snapshot    : View_Snapshot;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Context_Menu_Layout
   is
      use type Files.UI_Types.Context_Menu_Target;
   begin
      if not Snapshot.Context_Menu_Open
        or else Snapshot.Context_Menu_Target = Files.UI_Types.Context_Menu_None
      then
         return (others => <>);
      end if;

      --  The row set (which commands, and where the separators fall) is shared
      --  with the controller's keyboard navigation via Files.Commands so both
      --  agree on the menu; here it is only laid out and hit-tested.
      declare
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Snapshot.Context_Menu_Target,
              Listed_Elsewhere => Snapshot.Search_Results_Active or else Snapshot.In_Recent_View,
              In_Trash         => Snapshot.In_Trash_View,
              In_Recent        => Snapshot.In_Recent_View,
              Two_Files        => Snapshot.Two_Files_Selected,
              One_Folder       => Snapshot.One_Folder_Selected,
              Several          => Snapshot.Several_Selected,
              One_File         => Snapshot.One_File_Selected,
              Pictures         => Snapshot.Pictures_Selected,
              Two_Folders      => Snapshot.Two_Folders_Selected,
              PDFs             => Snapshot.PDFs_Selected,
              One_PDF          => Snapshot.PDF_Selected,
              Sound            => Snapshot.Sound_Selected,
              Last_Tab         => Snapshot.Active_Tab = Natural (Snapshot.Tab_Names.Length),
              Only_Tab         => Natural (Snapshot.Tab_Names.Length) <= 1,
              Elevation        => Snapshot.Can_Elevate,
              Split            => Snapshot.Split_View,
              Own_Commands     => Natural (Snapshot.Own_Commands.Length),
              Handover         => Snapshot.Handover);
      begin
         return Context_Menu_Of
           (Rows, Snapshot.Context_Menu_X, Snapshot.Context_Menu_Y, Width, Height, Line_Height);
      end;
   end Calculate_Context_Menu_Layout;
