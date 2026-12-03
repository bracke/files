separate (Check_All.Check_Test_Hook_Disarms)
   function Covered
     (Toks   : Token_List;
      Frames : Frame_Vectors.Vector;
      Guards : Guard_Vectors.Vector;
      Index  : Positive;
      Which  : Positive) return Boolean
   is
      Item      : constant Hook := Hooks (Which);
      Outermost : Frame;
      Enclosed  : Boolean := False;
      Next      : constant Positive := Statement_End (Toks, Index) + 1;

      function Around (Span : Frame) return Boolean is (Span.Start < Index and then Index < Span.Stop);
   begin
      --  The test itself: its own subprograms are what a handler may call.
      for Candidate of Frames loop
         if Candidate.Kind = Subprogram
           and then Around (Candidate)
           and then (not Enclosed or else Candidate.Start < Outermost.Start)
         then
            Outermost := Candidate;
            Enclosed := True;
         end if;
      end loop;

      for Construct of Frames loop
         if Around (Construct)
           and then Construct.Handler > Index
           and then Failure_Arm_Reaches
             (Toks, Frames, (if Enclosed then Outermost else Construct), Construct.Handler, Construct.Stop, Item)
         then
            return True;
         end if;
      end loop;

      if Word_At (Toks, Next, "begin") or else Word_At (Toks, Next, "declare") then
         for Construct of Frames loop
            if Construct.Start = Next
              and then Construct.Handler > 0
              and then Failure_Arm_Reaches
                (Toks, Frames, (if Enclosed then Outermost else Construct), Construct.Handler, Construct.Stop,
                 Item)
            then
               return True;
            end if;
         end loop;
      end if;

      --  A guard object declared by a subprogram around the arming (and
      --  not by one nested in that subprogram).
      for Declarer of Frames loop
         if Declarer.Kind = Subprogram and then Around (Declarer) then
            for Colon in Declarer.Start .. (if Declarer.Body_At > 0 then Declarer.Body_At else Index) loop
               if Is_Symbol (Toks (Colon), ":")
                 and then not (for some Nested of Frames =>
                                 Nested.Kind = Subprogram
                                 and then Declarer.Start < Nested.Start
                                 and then Nested.Start <= Colon
                                 and then Colon <= Nested.Stop)
               then
                  declare
                     Type_At : Positive := Colon + 1;
                  begin
                     while Word_At (Toks, Type_At, "aliased") or else Word_At (Toks, Type_At, "constant") loop
                        Type_At := Type_At + 1;
                     end loop;
                     Type_At := Past_Name_Prefix (Toks, Type_At);
                     if Type_At <= Toks.Last_Index
                       and then Toks (Type_At).Kind = Word
                       and then (for some Known of Guards =>
                                   Known.Disarmed = Which and then Known.Type_Name = Toks (Type_At).Text)
                     then
                        return True;
                     end if;
                  end;
               end if;
            end loop;
         end if;
      end loop;
      return False;
   end Covered;
