with Files.Commands.Context_Menus;
separate (Files_Suite.Commands)
   procedure Test_Every_Context_Menu_Fits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Commands.Context_Menus.Context_Menu_Row_Kind;
      Conditions : constant := 15;
      Longest    : Natural := 0;
   begin
      --  Every target under every mix of conditions, those no window can meet
      --  at once included: a menu with more rows than it may hold raises as
      --  it is built, at every frame while it is open.
      for Target in Files.UI_Types.Context_Menu_Target loop
         for Mix in 0 .. 2 ** Conditions - 1 loop
            declare
               function Holds (Condition : Natural) return Boolean is ((Mix / 2 ** Condition) mod 2 = 1);
               Menu : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
                 Files.Commands.Context_Menus.Context_Menu_Rows_For
                   (Target,
                    Listed_Elsewhere => Holds (0),
                    In_Trash         => Holds (1),
                    In_Recent        => Holds (2),
                    Two_Files        => Holds (3),
                    One_Folder       => Holds (4),
                    Several          => Holds (5),
                    One_File         => Holds (6),
                    Last_Tab         => Holds (7),
                    Only_Tab         => Holds (8),
                    Elevation        => Holds (9),
                    Split            => Holds (10),
                    Pictures         => Holds (11),
                    Two_Folders      => Holds (13),
                    Sound            => Holds (14),
                    Handover         =>
                      (Background => Holds (12), Mail => Holds (12), Bluetooth => Holds (12), Map => Holds (12)));
            begin
               Longest := Natural'Max (Longest, Menu.Count);
               Assert
                 (Menu.Count = 0
                  or else Menu.Rows (Menu.Count).Kind = Files.Commands.Context_Menus.Menu_Command,
                  "a menu ends with a command");
            end;
         end loop;
      end loop;
      Assert (Longest > 26, "a folder's menu in a split window is among them");
   end Test_Every_Context_Menu_Fits;
