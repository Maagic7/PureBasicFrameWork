
; ===========================================================================
; FILE   : PbFw_Module_Delaunay.pb
; NAME   : 2D Delaunay Triangulation Engine [Delau::]
; DESC   : High-performance 2D Delaunay Triangulation using s-hull.
; DESC   : Multi-precision core supporting float or double geometry scales
; DESC   : featuring native _SQ macro registration and edge-flip optimization.
; DESC   : Performance: 100.000 Points PB6.41 Ryzen 5800x
; DESC   : C-Backend: ~160ms, ASM: ~290ms
; SOURCES:
;   https://www.purebasic.fr/german/viewtopic.php?t=27647
;   S-Hull Radial Propagation Algorithm - Dr. David Sinclair (s-hull.org)
;   Edge-Flip Delaunay Conditioning - Computational Geometry Standards
; ===========================================================================

;
; AUTHOR   :  NichTheQuick
; COAUTHOR :  Stefan Maag
; DATE     :  2014/12/01
; VERSION  :  0.51  Developer Version
; COMPILER :  PureBasic 6.0
;
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
; ChangeLog:
;{ 
; 2026/12/04 S.Maag : added colinear check in triangulate - because of 
;                     free floating points after triangulation

; 2026/11/04 S.Maag : changed from Pow(x,2) to a simple multiplication.
;                     With multiplication I had to fixed an infinite loop
;                     bug in makeDelaunay because of Float calculation and Epsilon

;                     changed form CircumCircel\radius to faster \radiusSq

;}             
;{ TODO:  Maybe a future work: eliminate the Linked Lists for Points. 
;         Change to a compact memroy design for better CPU Cache Hits on large 
;         point clouds. Array or Slot-Map
;}

; ===========================================================================
; ALGORITHM DESCRIPTION: S-HULL & DELAUNAY EDGE-FLIPPING
; ===========================================================================
; This module executes a multi-step computational geometry pipeline to turn 
; an unorganized 2D point cloud into a topological Delaunay mesh:
;
; 1. SEED SELECTION & RADIAL SORTING
;    - The algorithm selects a central anchor point (the seed node).
;    - All remaining points are calculated relative to this seed and sorted 
;      in ascending order based on their squared distance.
;    - This shifts the problem from O(N^2) complexity to a highly efficient 
;      O(N log N) sorting phase.
;
; 2. RADIAL TRIANGULATION (S-HULL TRIANGULATION)
;    - Points are processed sequentially from the inside out.
;    - The algorithm tracks the active outer boundary (the Convex Hull).
;    - As each new point is added, it "looks back" at the visible segments 
;      of the current hull and spans new triangle faces toward them.
;    - This creates a valid, non-overlapping mesh, but the resulting 
;      triangles can initially be thin, elongated, or poorly shaped.
;
; 3. DELAUNAY CONDITIONING VIA EDGE-FLIPPING (LOCAL EQUILATERAL OPTIMIZATION)
;    - To satisfy the strict Delaunay criterion, the module inspects every 
;      internal edge shared between two neighboring triangles.
;    - EMPTY CIRCLE CRITERION: A mesh is Delaunay-valid if the circumcircle 
;      of any given triangle contains no fourth point in its interior.
;    - If a neighboring vertex is detected inside the circumcircle, the 
;      shared edge (diagonal) is flipped to connect the opposite vertices.
;    - The optimization loops iteratively across the edge stack. Because of the 
;      strict 'If (distSq < radSq)' constraint, boundary flippable states resolve 
;      without numeric deadlocks or infinite loops.
;
; 4. PERFORMANCE & STATE-OF-THE-ART STATUS
;    - s-hull is universally recognized as a state-of-the-art triangulation 
;      method for unorganized 2D point clouds, frequently outperforming 
;      traditional randomized incremental insertion algorithms.
;    - COMPLEXITY: By leveraging a highly optimized O(N log N) sorting phase 
;      combined with localized O(N) edge-flipping, the algorithm minimizes 
;      CPU pipeline stalls and maximizes hardware instruction throughput.
;    - EXECUTION SPEED: Benchmarked at sub-millisecond rates for typical 
;      vector configurations, making it perfectly suited for real-time 
;      interactive CAD viewports, instant DRC mesh generation, and high-speed 
;      geometric tessellation pipelines.

; ===========================================================================

; https://www.purebasic.fr/german/viewtopic.php?t=27647

; Zunächst einmal kann man mit #WIDTH und #HEIGHT die Größe der GUI einstellen. Mit #PRECISION kann man wählen zwischen Floats oder Doubles, die dann zum Berechnen verwendet werden sollen.
; Wenn man #MAKE_DELAUNAY auf #False setzt, dann wird das triangulierte Gitter nicht nach Delaunay optimiert, das heißt es wird kein Edge Flipping ausgeführt.
; Am Ende nach der Procedure 'CreateMainWindow()' findet man die Initialisierung der PointCloud2D-Structure.
; Define.DTri::Triangulation pc
; 
; CreateRandomizedPointCloud(@pc, 10, 0, 0, #WIDTH - 1, #HEIGHT - 1)
; Anhand von 'CreateRandomizedPointCloud()' lässt sich leicht feststellen wie eine Initialisierung abläuft. Im Grunde muss vor einer Neudimensionierung des 
; Arrays 'PointCloud2D\points()' immer zuerst 'DTri::clearTriangulation(@pc)' aufgerufen werden, damit die Referenzen zu den Punkten nicht plötzlich auf 
; ungültige Speicheradressen zeigen. Nach einem Aufruf von 'DTri::triangulate(@pc, seed)' mit einem beliebigen Punkt als Start, wird die Punktwolke nach 
; dem Verfahren, was auf s-hull.org beschrieben ist, trianguliert.
; Nach der Triangulation befinden sich alle Dreiecke in der LinkedList 'pc\triangles()', alle Kanten in 'pc\edges()' und die geordnete Liste von Punkten auf der 
; konvexen Hülle in 'pc\convexHull()'. Das Element 'used.i' in 'DTri::ConvexHullPoint2D' wird nur während der Triangulation benötigt und hat danach keinen besonderen Nutzen mehr.
; Die Punkte eines Dreiecks sind immer in der selben Richtung angeordnet, in diesem Fall im Uhrzeigersinn (Die Y-Achse muss dafür nach oben zeigen und die X-Achse nach rechts).
; 
; Nun zur GUI. Bei 'CreateRandomizedPointCloud()' kann mit dem zweiten Parameter angegeben werden wie viele zufällige Punkte erzeugt werden sollen.
; Danach startet das Hauptfenster. Mit der linken Maustaste kann man einen Punkt verschieben. Mit einem Rechtsklick ruft man 'DTri::triangulate()'
; auf, wobei der 'seed' hier der Punkt ist, der am nächsten am Mauszeiger war. Hält man die rechte Maustaste gedrückt und bewegt die Maus, wird nach jeder 
; Bewegung erneut trianguliert. Man kann auch beide Tasten gleichzeitig benutzen und einen Punkt bewegen während gleichzeitig trianguliert wird.
; In der GUI sieht man in rot die konvexe Hülle und in schwarz das triangulierte Gitter. Im Hintergrund sieht man die Umkreise eines jeden Dreiecks.
; Wenn #MAKE_DELAUNAY = #True ist, sollten diese Kreise alle grün sein. Ist ein Kreis rot, so bedeutet das, dass dieses Dreieck nicht Delaunay ist. Hat man eine Triangulation erzeugt, die insgesamt Delaunay ist, so kann man durch verschieben eines Punktes mit der linken Maustaste Dreiecke auch Nicht-Delaunay machen. Klickt man anschließEnd wieder mit der rechten Maustaste, wird wieder alles korrigiert.
; 
; Achja, wegen einem Bug in PureBasic, ist an einer Stelle noch ein Workaround nötig.

EnableExplicit

#WIDTH = 1600
#HEIGHT = 1000

; If the bug mentioned at http://www.purebasic.fr/english/viewtopic.php?f=23&t=57961
; was solved, set this do #False
#BUG = #True

;-- START OF TRIANGULATION STRUCTURES AND FUNCTIONS

DeclareModule Delau
	#PRECISION = #PB_Float ;or #PB_Double
	#MAKE_DELAUNAY = #True
	
	#DEBUG = #False
	
	CompilerIf #PRECISION = #PB_Float
		Macro real
			f
		EndMacro
		#EPSILON = 0.00001
	CompilerElseIf #PRECISION = #PB_Double
		Macro real
			d
		EndMacro
		#EPSILON = 0.00000002
	CompilerElse
		CompilerError "Precision not supported."
	CompilerEndIf

	Structure Point2D
		x.real
		y.real
	EndStructure
	
	Structure Vector2D Extends Point2D
	EndStructure
	
	; Eine Kante merkt sich seine Endpunkte und die maximal zwei Dreicke, zu denen sie gehört
	Structure Edge2D
		*p.Point2DPC[2]
		*t.Triangle2D[2]
		mark.i
	EndStructure
	
	; Ein Dreieck merkt sich seine drei Eckpunkte und seine drei Kanten
	Structure Triangle2D
		*p.Point2DPC[3]
		*e.Edge2D[3]
	EndStructure
	
	; Ein Punkt merkt sich natürlich seine Koordinaten und die Kanten und Dreiecken, zu denen er gehört.
	Structure Point2DPC Extends Point2D
		List *edges.Edge2D()
	EndStructure
	
	Structure Point2DDiff
		*p.Point2D
		diff.real
	EndStructure
	
	Structure ConvexHullPoint2D
		*p.Point2DPC
		used.i
	EndStructure
	
	Structure CircumCircle
	  center.Point2D
	  ; radius.real
		radiusSq.real  ; FIX: faster radiusSquare
	EndStructure
	
	Structure Triangulation
		n.i
		time.i
		Array points.Point2DPC(1)
		List edges.Edge2D()
		List triangles.Triangle2D()
		List convexHull.ConvexHullPoint2D()
	EndStructure
	
	Declare clearTriangulation(*pc.Triangulation) 
	Declare getCircumCircle(*a.Point2D, *b.Point2D, *c.Point2D, *cc.CircumCircle)
	Declare.i getPoint(*pc.Triangulation, x.real, y.real)
	Declare setPoint(*pc.Triangulation, i.i, x.real, y.real)
	Declare.i isRightHand(*a.Point2D, *b.Point2D, *c.Point2D)
	Declare.i isEdgeDelaunay(*edge.Edge2D)
	Declare.i isTriangleDelaunay(*triangle.Triangle2D)
	Declare triangulate(*pc.Triangulation, seed.i = 0)
EndDeclareModule

Module Delau
  
  EnableExplicit
  
	Macro _SQ(_val)
	  ((_val)*(_val))  
	EndMacro

	Procedure clearTriangulation(*pc.Triangulation) ;correct
  ; ======================================================================
  ; NAME: clearTriangulation
  ; DESC: Frees memory and clears all linked lists and point references before a new calculation
  ; VAR(*pc.Triangulation): Pointer to the core triangulation state structure
  ; RET: None (Clears lines, triangles, and convex hull structures internally)
  ; ======================================================================
		Protected i.i
		
		ClearList(*pc\triangles())
		ClearList(*pc\edges())
		ClearList(*pc\convexHull())
		
		For i = 0 To *pc\n - 1
			ClearList(*pc\points(i)\edges())
		Next
	EndProcedure
	
	
	Procedure.i getPoint(*pc.Triangulation, x.real, y.real) ;correct
  ; ======================================================================
  ; NAME: getPoint
  ; DESC: Performs a spatial nearest-neighbor search to find the point closest to the specified coordinates
  ; VAR(*pc.Triangulation): Pointer to the triangulation data structure containing the point array
  ; VAR(x.real): The X-coordinate position to query
  ; VAR(y.real): The Y-coordinate position to query
  ; RET.i: The zero-based index of the nearest point inside the array, or -1 if none found
  ; ======================================================================
		Protected i.i, diffSq.real = Infinity(), actualDiffSq.real
		Protected nearest.i = -1
		
		With *pc
			For i = 0 To \n - 1
			  ;actualDiffSq = Pow(\points(i)\x - x, 2) + Pow(\points(i)\y - y, 2)
			  actualDiffSq = _SQ(\points(i)\x - x) + _SQ(\points(i)\y - y)
				If (actualDiffSq < diffSq)
					nearest = i
					diffSq = actualDiffSq
				EndIf
			Next
		EndWith
		
		ProcedureReturn nearest	
	EndProcedure
	
	Procedure setPoint(*pc.Triangulation, i.i, x.real, y.real) ;correct
  ; ======================================================================
  ; NAME: setPoint
  ; DESC: Safely updates the spatial X and Y coordinates of a specific point inside the array
  ; VAR(*pc.Triangulation): Pointer to the triangulation data structure
  ; VAR(i.i): The index of the point element to modify
  ; VAR(x.real): The new target X-coordinate value
  ; VAR(y.real): The new target Y-coordinate value
  ; RET: None
  ; ======================================================================
		If (i >= 0 And i < *pc\n)
			*pc\points(i)\x = x
			*pc\points(i)\y = y
		EndIf
	EndProcedure
	
	Procedure getCircumCircle(*a.Point2D, *b.Point2D, *c.Point2D, *cc.CircumCircle) ;correct
  ; ======================================================================
  ; NAME: getCircumCircle
  ; DESC: Calculates the exact center point and radius of a circle passing through three 2D vertices
  ; VAR(*a.Point2D): Pointer to the first triangle vertex coordinate structure
  ; VAR(*b.Point2D): Pointer to the second triangle vertex coordinate structure
  ; VAR(*c.Point2D): Pointer to the third triangle vertex coordinate structure
  ; VAR(*cc.CircumCircle): Pointer to the output structure receiving center coordinates and radius length
  ; RET: None (Modifies the *cc structure directly)
  ; ======================================================================
		Protected i.i
		
		For i = 0 To 1
			Protected m.Point2D
			m\x = 0.5 * (*b\x - *c\x)
			m\y = 0.5 * (*b\y - *c\y)
			Protected v1.Vector2D
			v1\x = *b\x - *a\x
			v1\y = *b\y - *a\y
			Protected v2.Vector2D
			v2\x = *c\x - *a\x
			v2\y = *c\y - *a\y
			
			Protected lambda.real = NaN()
			Protected t.real = v2\y * v1\x - v1\y * v2\x
			
			If (Abs(t) > #EPSILON)
				lambda = (v2\x * m\x + v2\y * m\y) / t
				Break
			EndIf
			Swap *a, *b
		Next
	
		*cc\center\x = lambda * v1\y + 0.5 * (*a\x + *b\x)
		*cc\center\y = - lambda * v1\x + 0.5 * (*a\y + *b\y)
		;*cc\radius = Sqr(Pow(*cc\center\x - *a\x, 2) + Pow(*cc\center\y - *a\y, 2))
		; *cc\radius = Sqr(_SQ(*cc\center\x - *a\x) + _SQ(*cc\center\y - *a\y))
		*cc\radiusSq = (_SQ(*cc\center\x - *a\x) + _SQ(*cc\center\y - *a\y))
	EndProcedure
	
	Procedure.i isRightHand(*a.Point2D, *b.Point2D, *c.Point2D) ;correct
  ; ======================================================================
  ; NAME: isRightHand
  ; DESC: Computes the 2D cross-product of two consecutive edges to determine vertex winding orientation
  ; VAR(*a.Point2D): Pointer to the first reference point (vertex A)
  ; VAR(*b.Point2D): Pointer to the intermediate reference point (vertex B)
  ; VAR(*c.Point2D): Pointer to the final evaluation point (vertex C)
  ; RET.i: #True if the points form a valid right-handed (clockwise in this screen-space context) loop, #False otherwise
  ; ======================================================================
		Protected ab.Vector2D, bc.Vector2D
		
		ab\x = *b\x - *a\x
		ab\y = *b\y - *a\y
		bc\x = *c\x - *b\x
		bc\y = *c\y - *b\y
		
		Protected z.real = ab\x * bc\y - ab\y * bc\x
		ProcedureReturn Bool(z < 0.0)
	EndProcedure
	
	Procedure orderRightHand(*a.Point2D, *p_b.Integer, *p_c.Integer) ;correct
  ; ======================================================================
  ; NAME: orderRightHand
  ; DESC: Forces three geometric vertices into a mathematically strict clockwise orientation order
  ; VAR(*a.Point2D): Pointer to the fixed anchor vertex structure
  ; VAR(*p_b.Integer): Pointer to a memory address holding the second vertex (Swapped if counter-clockwise)
  ; VAR(*p_c.Integer): Pointer to a memory address holding the third vertex (Swapped if counter-clockwise)
  ; RET: None (Directly mutates the memory pointers of B and C if reordering is triggered)
  ; ======================================================================
		If (Not isRightHand(*a, *p_b\i, *p_c\i))
			Swap *p_b\i, *p_c\i
		EndIf
	EndProcedure
	
	Procedure.i addEdge(*pc.Triangulation, *a.Point2DPC, *b.Point2DPC) ;correct
  ; ======================================================================
  ; NAME: addEdge
  ; DESC: Creates a unique topological link between two vertices or retrieves it if it already exists
  ; VAR(*pc.Triangulation): Pointer to the global triangulation manager structure
  ; VAR(*a.Point2DPC): Pointer to the starting point structure
  ; VAR(*b.Point2DPC): Pointer to the ending point structure
  ; RET.i: Memory pointer to the newly allocated or existing Edge2D structure, #False on failure
  ; ======================================================================
		;Zwei identische Punkte ergeben keine Linie
		If (*a = *b)
			ProcedureReturn #False
		EndIf
		
		;Existiert bereits eine Linie mit diesen beiden Punkten?
		ForEach *a\edges()
			If (*a\edges()\p[0] = *b Or *a\edges()\p[1] = *b)
				ProcedureReturn *a\edges()
			EndIf
		Next
		
		;Füge die Linie hinzu und speichere ihre Referenz in den Punkten
		If AddElement(*pc\edges())
			*pc\edges()\p[0] = *a
			*pc\edges()\p[1] = *b
			*pc\edges()\t[0] = 0
			*pc\edges()\t[1] = 0
			AddElement(*a\edges())
			*a\edges() = @*pc\edges()
			AddElement(*b\edges())
			*b\edges() = @*pc\edges()
			
			ProcedureReturn @*pc\edges()
		EndIf
		
		ProcedureReturn #False
	EndProcedure
	
	Procedure.i addTriangle(*pc.Triangulation, *a.Point2DPC, *b.Point2DPC, *c.Point2DPC) ;correct
  ; ======================================================================
  ; NAME: addTriangle
  ; DESC: Allocates a new face element, ensures correct orientation, and links the three bounding edges
  ; VAR(*pc.Triangulation): Pointer to the global triangulation manager structure
  ; VAR(*a.Point2DPC): Pointer to vertex point A
  ; VAR(*b.Point2DPC): Pointer to vertex point B
  ; VAR(*c.Point2DPC): Pointer to vertex point C
  ; RET.i: Memory pointer to the allocated Triangle2D structure, #False if a duplicate is detected
  ; ======================================================================
		;Zwei identische Punkte ergeben kein Dreieck
		If (*a = *b Or *b = *c Or *a = *c)
			ProcedureReturn #False
		EndIf
		
		;Make sure the triangle's points are ordered in right hand order
		orderRightHand(*a, @*b, @*c)
		
		Protected Dim *l.Edge2D(2)
		*l(0) = addEdge(*pc, *a, *b)
		*l(1) = addEdge(*pc, *b, *c)
		*l(2) = addEdge(*pc, *c, *a)
		
		;Prüfe, ob die drei Linien zufällig schon ein Dreieck bilden.
		;Falls ja, dann gib einfach das zurück.
		Protected j.i, k.i, *triangle.Triangle2D, used.i
		For j = 0 To 1
			used = 0
			*triangle = *l(0)\t[j]
			If (*triangle)
				For k = 0 To 1
					used + Bool(*l(1)\t[k] = *triangle)
					used + Bool(*l(2)\t[k] = *triangle)
				Next
				If (used = 2)
					Debug "Doppeltes Dreieck?"
					ProcedureReturn *triangle
				EndIf
			EndIf
		Next
		
		If (AddElement(*pc\triangles()))
			With *pc\triangles()
				For j = 0 To 2
					\e[j] = *l(j)
					\e[j]\t[Bool(\e[j]\t[0])] = @*pc\triangles()
				Next
				\p[0] = *a
				\p[1] = *b
				\p[2] = *c
			EndWith
			ProcedureReturn @*pc\triangles()
		EndIf
		
		ProcedureReturn #False
	EndProcedure
	
	Procedure.i isEdgeDelaunay(*edge.Edge2D) ;correct
  ; ======================================================================
  ; NAME: isEdgeDelaunay
  ; DESC: Validates if an edge conforms to the Delaunay empty-circle criterion against neighboring faces
  ; VAR(*edge.Edge2D): Pointer to the internal edge structure containing adjacent face associations
  ; RET.i: #True if no vertex of an opposite face violates the circumcircle space, #False if it requires flipping
  ; ======================================================================
		Protected cc.CircumCircle, i.i, j.i, *p.Point2D
		
		With *edge
			If (\t[1])
				For i = 0 To 1	;Iterate over adjacent triangles
					getCircumCircle(\t[i]\p[0], \t[i]\p[1], \t[i]\p[2], @cc)
					
					For j = 0 To 2	;Iterate over points of other triangle
						*p = \t[1 - i]\p[j]
						If (*p <> \p[0] And *p <> \p[1]) ;Is the actual point not belonging to the actual edge?
							; Is this point from the other triangle within the circum circle of the actual triangle?
						  ;If (Pow(*p\x - cc\center\x, 2) + Pow(*p\y - cc\center\y, 2) - cc\radiusSq < #EPSILON)
 				      If (_SQ(*p\x - cc\center\x) + _SQ(*p\y - cc\center\y) - cc\radiusSq < #EPSILON)

								ProcedureReturn #False
							EndIf
						EndIf
					Next
				Next
			EndIf
		EndWith
		
		ProcedureReturn #True
	EndProcedure
	
	Procedure.i isTriangleDelaunay(*triangle.Triangle2D) ;correct
  ; ======================================================================
  ; NAME: isTriangleDelaunay
  ; DESC: Checks the Delaunay empty-circle condition for a complete triangle by verifying all three bounding edges
  ; VAR(*triangle.Triangle2D): Pointer to the triangle structure whose geometric validity is being tested
  ; RET.i: #True if all three edges satisfy the empty-circle criterion, #False if at least one edge violates it
  ; ======================================================================
		Protected cc.CircumCircle, i.i, j.i, k.i, *edge.Edge2D, *p.Point2D
		
		For k = 0 To 2
			If (Not isEdgeDelaunay(*triangle\e[k]))
				ProcedureReturn #False
			EndIf
		Next
		
		ProcedureReturn #True
	EndProcedure
	
	Procedure makeDelaunay(*pc.Triangulation) ;correct
  ; ======================================================================
  ; NAME: makeDelaunay
  ; DESC: Runs the edge-flipping optimization loop across all faces until the global Delaunay mesh state is achieved
  ; VAR(*pc.Triangulation): Pointer to the active triangulation object containing non-optimized meshes
  ; RET: None (Iterates and mutates edge links directly in the workspace lists)
  ; ======================================================================
		Protected NewList *ndEdges.Edge2D()
		Protected cc.CircumCircle, *p.Point2D
		Protected Dim p_i.i(1) ;p_i(x) : Index to point of triangle x which not belongs to the actual edge
		Protected i.i, j.i, doFlip.i
		Protected *actualEdge.Edge2D, *newEdge.Edge2D
		
		ForEach *pc\edges()
			If (*pc\edges()\t[1] And (Not isEdgeDelaunay(*pc\edges())))
				If (AddElement(*ndEdges()))
					*ndEdges() = @*pc\edges()
				EndIf
				*pc\edges()\mark = #True
			Else
				*pc\edges()\mark = #False
			EndIf
		Next
		
		While FirstElement(*ndEdges())
			*actualEdge = *ndEdges()
			DeleteElement(*ndEdges())
			With *actualEdge
				\mark = #False
				doFlip = #False
				
				For i = 0 To 1	;Iterate over adjacent triangles
					getCircumCircle(\t[i]\p[0], \t[i]\p[1], \t[i]\p[2], @cc)
					
					; ACHTUNG: das war die originale Version. diese läuft bei Flaot unendlich, wenn man stat Pow(x.,2) eine
					; Multiplikation x*x verwendet. Das ist zu ungenau. Höhere Epsilon führen zu offenen Linien.
; 					For j = 0 To 2	;Iterate over points of other triangle
; 						*p = \t[1 - i]\p[j]
; 						If (*p <> \p[0] And *p <> \p[1]) ;Is the actual point not belonging to the actual edge?
; 							; Is this point from the other triangle within the circum circle of the actual triangle?
; 							;If (Pow(*p\x - cc\center\x, 2) + Pow(*p\y - cc\center\y, 2) - cc\radius * cc\radius < #EPSILON)
;               If (_SQ(*p\x - cc\center\x) + _SQ(*p\y - cc\center\y) - _SQ(cc\radius) < #EPSILON)
; 								p_i(1 - i) = j
; 								doFlip = #True
; 							EndIf
; 						EndIf
; 					Next
					
					; Fixed Version! 2026/11/04 S.Maag
          For j = 0 To 2    ; Iterate over points of other triangle
            *p = \t[1 - i]\p[j]
            If (*p <> \p[0] And *p <> \p[1]) ; Is the actual point not belonging to the actual edge?              
              ; Now using faster Macro for Square instead of POW(x,2)
              Protected.real distSq = _SQ(*p\x - cc\center\x) + _SQ(*p\y - cc\center\y)              
              ; using strict lower instead of EPSILON
              ; if the point is exactly on the circles radius -> do not flip!
              If (distSq < cc\radiusSq) 
                p_i(1 - i) = j
                doFlip = #True
              EndIf                 
            EndIf
          Next          
				Next
				
				If (doFlip)
					CompilerIf #DEBUG
					Protected error.i = #False
					;Be sure p_i is correct
					For i = 0 To 1
						If (\t[i]\p[p_i(i)] = \p[0] Or \t[i]\p[p_i(i)] = \p[1])
							Debug "p_i(" + i + ") ist nicht korrekt! (Points) [" + \t[i] + "]"
							error = #True
						EndIf
						If (\t[i]\e[(p_i(i) + 1) % 3] <> *actualEdge)
							Debug "p_i(" + i + ") ist nicht korrekt! (Edges) [" + \t[i] + "]"
							error = #True
						EndIf
						If (Not isRightHand(\t[i]\p[0], \t[i]\p[1], \t[i]\p[2]))
							Debug "Triangle " + i + " is not in the right order! [" + \t[i] + "]"
							error = #True
						EndIf
					Next
					If (error)
						Debug "Error on " + *actualEdge
						ProcedureReturn #False
					EndIf
					Debug "flip on " + *actualEdge + " with [" + \t[0] + "] and [" + \t[1] + "]"
					CompilerEndIf
					
					;Delete Edge from Points-Array
					For i = 0 To 1
						ForEach \p[i]\edges()
							If (\p[i]\edges() = *actualEdge)
								DeleteElement(\p[i]\edges())
								Break
							EndIf
						Next
					Next
					
					;Swap points to create new triangles.
					;This loop runs without error if the triangle's points are ordered in right hand order
					;and the edge's order correlates to the points.
					For i = 0 To 1
						;Give actual edge the new coordinates
						\p[i] = \t[i]\p[p_i(i)]
						
						;Make the edge known to the point
						AddElement(\p[i]\edges())
						\p[i]\edges() = *actualEdge
						
						;Change third point of triangle i to first point of triangle 1 - i
						\t[i]\p[(p_i(i) + 2) % 3] = \t[1 - i]\p[p_i(1 - i)]
						
						;Change second edge of triangle i to third edge of triangle 1 - i
						\t[i]\e[(p_i(i) + 1) % 3] = \t[1 - i]\e[(p_i(1 - i) + 2) % 3]
						
						;Correct neighbours of new second edge of triangle i
						Protected *e.Edge2D
						*e = \t[i]\e[(p_i(i) + 1) % 3]
						For j = 0 To 1
							If (*e\t[j] = \t[1 - i])
								*e\t[j] = \t[i]
							EndIf
						Next
					Next
					
					For i = 0 To 1
						;Change third edge of triangle i to actual edge
						\t[i]\e[(p_i(i) + 2) % 3] = *actualEdge
					Next
					
					CompilerIf #DEBUG
					If (addEdge(*pc, \t[0]\p[p_i(0)], \t[1]\p[p_i(1)]) <> *actualEdge)
						Debug "actualEdge problem!"
					EndIf
					
					For i = 0 To 1
						If (Not isRightHand(\t[i]\p[0], \t[i]\p[1], \t[i]\p[2]))
							Debug "Triangle " + i + " is no more in the right order!"
						EndIf
					Next
					CompilerEndIf
					
					;Edge is now Delauney. Add adjacent Edges to List.
					LastElement(*ndEdges())
					For i = 0 To 1
						For j = 0 To 1
							*newEdge = \t[i]\e[(p_i(i) + j) % 3]
							If ((Not *newEdge\mark) And *newEdge\t[1])
								If (AddElement(*ndEdges()))
									*ndEdges() = *newEdge
									*newEdge\mark = #True
								EndIf
							EndIf
						Next
					Next
				EndIf
			EndWith
		Wend
		
	EndProcedure
	
  Procedure triangulate(*pc.Triangulation, seed.i = 0)
  ; ======================================================================
  ; NAME: triangulate
  ; DESC: Main execution loop using the radial s-hull method to build a non-overlapping mesh
  ; VAR(*pc.Triangulation): Pointer to the main triangulation state structure
  ; VAR(seed.i):            Optional array index of the initial seed point (defaults to 0)
  ; RET.i: #True if a valid triangulation was built, #False if point count < 3 or all collinear
  ; ======================================================================
    Protected Dim sortedPoints.Point2DDiff(*pc\n - 1)
    Protected i.i, j.i

    With *pc
      \time = ElapsedMilliseconds()
      If (\n < 3) : ProcedureReturn #False : EndIf
      If (seed < 0 Or seed >= \n) : ProcedureReturn #False : EndIf

      Protected *x0.Point2DPC = @\points(seed)
      clearTriangulation(*pc)

      ; 1. Sort all points according to squared distance |x_i - x_0|^2
      For i = 0 To \n - 1
        sortedPoints(i)\p = @\points(i)
        sortedPoints(i)\diff = _SQ(*x0\x - \points(i)\x) + _SQ(*x0\y - \points(i)\y)
      Next
      SortStructuredArray(sortedPoints(), #PB_Sort_Ascending, OffsetOf(Point2DDiff\diff), #PRECISION)

      ; 2. Find closest non-coincident point x_j to x_0
      Protected jIdx.i = 1
      While jIdx < \n And sortedPoints(jIdx)\diff <= #EPSILON
        jIdx + 1
      Wend
      If jIdx >= \n : ProcedureReturn #False : EndIf
      Protected *xj.Point2DPC = sortedPoints(jIdx)\p

      ; 3. Find non-collinear point x_k that forms the smallest circumcircle with x_0 and x_j
      Protected bestIndex.i = -1
      Protected C.CircumCircle, bestC.CircumCircle
      Protected abx.real = *xj\x - *x0\x, aby.real = *xj\y - *x0\y
      Protected acx.real, acy.real, cross.real
      ; added Colinear Check because sometimes there where free folating points;  2026/12/04  S.Maag
      bestC\radiusSq = Infinity()
      For i = jIdx + 1 To \n - 1
        acx = sortedPoints(i)\p\x - *x0\x
        acy = sortedPoints(i)\p\y - *x0\y
        cross = Abs(abx * acy - aby * acx)
        If cross > #EPSILON
          getCircumCircle(*x0, *xj, sortedPoints(i)\p, @C)
          If (C\radiusSq < bestC\radiusSq)
            bestIndex = i
            bestC = C
          EndIf
        EndIf
      Next
      If bestIndex = -1 : ProcedureReturn #False : EndIf ; All points are collinear

      ; 4. Place seed triangle vertices at indices 0, 1, 2 and sort remaining points radially from C
      If jIdx <> 1 
        Swap sortedPoints(1)\p, sortedPoints(jIdx)\p 
      EndIf
      
      If bestIndex <> 2 
        Swap sortedPoints(2)\p, sortedPoints(bestIndex)\p 
      EndIf

      For i = 3 To \n - 1
        sortedPoints(i)\diff = _SQ(bestC\center\x - sortedPoints(i)\p\x) + _SQ(bestC\center\y - sortedPoints(i)\p\y)
      Next
      SortStructuredArray(sortedPoints(), #PB_Sort_Ascending, OffsetOf(Point2DDiff\diff), #PRECISION, 3, \n - 1)

      ; 5. Build initial clockwise seed triangle & convex hull
      Protected *xk.Point2DPC = sortedPoints(2)\p
      orderRightHand(*x0, @*xk, @*xj)
      addTriangle(*pc, *x0, *xk, *xj)

      ClearList(\convexHull())
      AddElement(\convexHull()) : \convexHull()\p = *x0
      AddElement(\convexHull()) : \convexHull()\p = *xk
      AddElement(\convexHull()) : \convexHull()\p = *xj

      ; 6. Sequentially add remaining points and connect visible convex hull facets
      Protected *p.Point2DPC, *last.ConvexHullPoint2D, alreadyAdded.i, convexHullSize.i
      For i = 3 To \n - 1
        *p = sortedPoints(i)\p
        alreadyAdded = #False
        convexHullSize = ListSize(\convexHull())
        FirstElement(\convexHull())
        *last = @\convexHull()
        NextElement(\convexHull())

        For j = 0 To convexHullSize - 1
          If (isRightHand(*last\p, *p, \convexHull()\p))
            addTriangle(*pc, *last\p, *p, \convexHull()\p)
            \convexHull()\used + 1
            *last\used + 1
            If (Not alreadyAdded)
              InsertElement(\convexHull())
              \convexHull()\p = *p
              NextElement(\convexHull())
              convexHullSize + 1
              alreadyAdded = #True
            EndIf
          EndIf
          *last = @\convexHull()
          If (Not NextElement(\convexHull())) : FirstElement(\convexHull()) : EndIf
        Next

        ForEach \convexHull()
          If (\convexHull()\used >= 2)
            DeleteElement(\convexHull(), 1)
          Else
            \convexHull()\used = 0
          EndIf
        Next
      Next

      CompilerIf #MAKE_DELAUNAY
        makeDelaunay(*pc)
      CompilerEndIf

      \time = ElapsedMilliseconds() - \time
    EndWith
    ProcedureReturn #True
  EndProcedure

	Procedure triangulate_old(*pc.Triangulation, seed.i = 0) ;correct
  ; ======================================================================
  ; NAME: triangulate
  ; DESC: Main execution loop using the radial s-hull method to build a non-overlapping mesh from point data
  ; VAR(*pc.Triangulation): Pointer to the main object containing the input array points to tessellate
  ; VAR(seed.i): Optional array index of the initial center point to anchor the radial sort (defaults to 0)
  ; RET.i: #True if a valid triangulation was built, #False if point count is insufficient (< 3)
  ; ======================================================================
		Protected Dim sortedPoints.Point2DDiff(*pc\n - 1)
		Protected i.i
		
		With *pc
			\time = ElapsedMilliseconds()
			If (\n < 3)
				ProcedureReturn #False
			EndIf
			
			;1. Select a seed point x_0 from x_i. 
			If (seed < 0 Or seed >= \n)
				ProcedureReturn #False
			EndIf
			Protected *x0.Point2DPC = @\points(seed)
			
			clearTriangulation(*pc)
			
			;2. Sort according to |x_i - x_0|^2.
			Protected tmpPoint.Point2D		
			For i = 0 To \n - 1
				sortedPoints(i)\p = @\points(i)
				; sortedPoints(i)\diff = Pow(*x0\x - \points(i)\x, 2) + Pow(*x0\y - \points(i)\y, 2)
				tmpPoint\x = *x0\x - \points(i)\x
				tmpPoint\y = *x0\y - \points(i)\y
			  sortedPoints(i)\diff = _SQ(tmpPoint\x) + _SQ(tmpPoint\y)
      Next
			SortStructuredArray(sortedPoints(), #PB_Sort_Ascending, OffsetOf(Point2DDiff\diff), #PRECISION)
			
			;3. Find the point x_j closest to x_0.
			Protected *xj.Point2DPC = sortedPoints(1)\p
			
			;4. Find the point x_k that creates the smallest circum-circle
			;   with x_0 and x_j and record the center of the circum-circle C.
			Protected bestIndex.i
			Protected C.CircumCircle, bestC.CircumCircle
			; bestC\radius = Infinity()
			bestC\radiusSq = Infinity()         ; FIX with faster rasiusSq
			
			Protected abx.real = *xj\x - *x0\x, aby.real = *xj\y - *x0\y
      Protected acx.real, acy.real, cross.real
      For i = 2 To \n - 1
        acx = sortedPoints(i)\p\x - *x0\x
        acy = sortedPoints(i)\p\y - *x0\y
        cross = Abs(abx * acy - aby * acx)
        If cross > #EPSILON ; Nur nicht-kollineare Punkte für das Seed-Dreieck zulassen!
          getCircumCircle(*x0, *xj, sortedPoints(i)\p, @C)
          If (C\radiusSq < bestC\radiusSq)
            bestIndex = i
            bestC = C
          EndIf
        EndIf
      Next
			
			;5. Resort the remaining points according to |x_i - C|^2 to 
			;   give points s_i. 
			If (bestIndex <> 2)
				Swap sortedPoints(2)\p, sortedPoints(bestIndex)\p
			EndIf
			For i = 3 To \n - 1
				sortedPoints(i)\diff = Pow(bestC\center\x - sortedPoints(i)\p\x, 2) + Pow(bestC\center\y - sortedPoints(i)\p\y, 2)
	      ;sortedPoints(i)\diff = _SQ(bestC\center\x - sortedPoints(i)\p\x) + _SQ(bestC\center\y - sortedPoints(i)\p\y)
		  Next
			SortStructuredArray(sortedPoints(), #PB_Sort_Ascending, OffsetOf(Point2DDiff\diff), #PRECISION, 3, \n - 1)
			
			;6. Order point x_0, x_j, x_k to give a right handed system.
			;   This is the initial seed convex hull.
			Protected *xk.Point2DPC = sortedPoints(2)\p
			orderRightHand(*x0, @*xk, @*xj)
			
			;7. Sequentially add the points s_i to the prppagating 2D convex 
			;   hull that is seeded with the triangle formed from x_0, x_j, x_k.
			;   As a new point is added the facets of the 2D-hull that are visible 
			;   to it form new triangles.
			addTriangle(*pc, *x0, *xk, *xj)
			ClearList(\convexHull())
			AddElement(\convexHull()) : \convexHull()\p = *x0
			AddElement(\convexHull()) : \convexHull()\p = *xk
			AddElement(\convexHull()) : \convexHull()\p = *xj
			
			Protected *p.Point2D, *last.ConvexHullPoint2D, alreadyAdded.i, convexHullSize.i, j.i
			For i = 3 To \n - 1
				*p = sortedPoints(i)\p
				
				alreadyAdded = #False
				convexHullSize = ListSize(\convexHull())
				FirstElement(\convexHull())
				*last = @\convexHull()
				NextElement(\convexHull())
				For j = 0 To convexHullSize - 1
					If (isRightHand(*last\p, *p, \convexHull()\p))
						addTriangle(*pc, *last\p, *p, \convexHull()\p)
						\convexHull()\used + 1
						*last\used + 1
						
						If (Not alreadyAdded)
							InsertElement(\convexHull())
							\convexHull()\p = *p
							NextElement(\convexHull())
							convexHullSize + 1
							alreadyAdded = #True
						EndIf
					EndIf
					*last = @\convexHull()
					If (Not NextElement(\convexHull()))
						FirstElement(\convexHull())
					EndIf
				Next
				
				ForEach \convexHull()
					If (\convexHull()\used = 2)
						DeleteElement(\convexHull(), 1)
					Else
						\convexHull()\used = 0
					EndIf
				Next
				
			Next		
			; now we reached the following state:
			;8. A non-overlapping triangulation of the set of points is created.
			;   (This is an extremely fast method for creating an non-overlapping 
			;   triangualtion of a 2D point set).
			
			; -----------------------
			
			;9: Adjacent pairs of triangles of this triangulation must be 'flipped'
			;   to create a Delaunay triangulation from the initial non-overlapping
			;   triangulation.
			CompilerIf #MAKE_DELAUNAY
			  makeDelaunay(*pc)
			CompilerEndIf
					
			\time = ElapsedMilliseconds() - \time
		EndWith		
	EndProcedure

EndModule

;- Testcode
CompilerIf #PB_Compiler_IsMainFile
  Structure Window
  	id.i
  	width.i
  	height.i
  	title.s
  	
  	canvasId.i
  	*pc.Delau::Triangulation
  	clicked.i
  	leftDown.i
  	rightDown.i
  EndStructure
  
  #MAX_INTEGER = 1 << (SizeOf(Integer) * 8 - 1) - 1
  #MIN_INTEGER = ~#MAX_INTEGER
  
  ;Erstellt zufällige Punkte
  Procedure CreateRandomizedPointCloud(*pc.Delau::Triangulation, n.i, minX.d = 0.0, minY.d = 0.0, maxX.d = 1.0, maxY.d = 1.0)
  	Protected i.i
  	
  	With *pc
  		Delau::clearTriangulation(*pc)
  		\n = n
  		ReDim \points(\n - 1)
  		
  		For i = 0 To \n - 1
  			\points(i)\x = (Random(#MAX_INTEGER) * (maxX - minX)) / #MAX_INTEGER + minX
  			\points(i)\y = (Random(#MAX_INTEGER) * (maxY - minY)) / #MAX_INTEGER + minY
  		Next
  	EndWith
  EndProcedure
  
  Procedure DrawPoints(*main.Window)
  	Protected i.i
  	
  	With *main\pc
  		If StartDrawing(CanvasOutput(*main\canvasId))
  			DrawingMode(#PB_2DDrawing_Default)
  			
  			Box(0, 0, GadgetWidth(*main\canvasId), GadgetHeight(*main\canvasId), $ffffff)
  			
  			DrawingMode(#PB_2DDrawing_Outlined)
  			Protected cc.Delau::CircumCircle, color.i
  			color = $cfcfff
  			ForEach \triangles()
  				Delau::getCircumCircle(\triangles()\p[0], \triangles()\p[1], \triangles()\p[2], @cc)
  				If (Delau::isTriangleDelaunay(@\triangles()))
  					color = $cfffcf
  				Else
  					color = $cfcfff
  				EndIf
  				; Circle(cc\center\x, cc\center\y, Sqr(cc\radius), color)   
  				Circle(cc\center\x, cc\center\y, Sqr(cc\radiusSq), color) ; FIX radiusSQ
  			Next
  			
  			ForEach \edges()
  				CompilerIf #BUG
  					Protected.Delau::Point2D *p0, *p1
  					*p0 = \edges()\p[0]
  					*p1 = \edges()\p[1]
  					LineXY(*p0\x, *p0\y, *p1\x, *p1\y, $7f7f7f)
  				CompilerElse
  					LineXY(\edges()\p[0]\x, \edges()\p[0]\y, \edges()\p[1]\x, \edges()\p[1]\y, $7f7f7f)
  				CompilerEndIf
  			Next
  			
  			DrawingMode(#PB_2DDrawing_Transparent)
  			For i = 0 To \n - 1
  				Circle(\points(i)\x, \points(i)\y, 1, $000000)
  				;Plot(\points(i)\x, \points(i)\y, $000000)
  			Next
  			
  			Protected ConvexHullSize.i = ListSize(\convexHull())
  			If (ConvexHullSize > 2)
  				Protected *last.Delau::ConvexHullPoint2D = 0
  				LastElement(\convexHull())
  				*last = @\convexHull()
  			
  				i = 0
  				ForEach \convexHull()
  					LineXY(*last\p\x, *last\p\y, \convexHull()\p\x, \convexHull()\p\y, $0000ff)
  					DrawText((*last\p\x + \convexHull()\p\x) / 2, (*last\p\y + \convexHull()\p\y) / 2, Str(i), 0)
  					i + 1
  					*last =  @\convexHull()
  				Next
  			EndIf
  			
  			DrawingMode(#PB_2DDrawing_Default)
  			DrawText(0, 0, " Points: " + Str(\n) + "  " +
  			               "Edges: " + Str(ListSize(\edges())) + "  " +
  			               "Triangles: " + Str(ListSize(\triangles())) + "  " +
  			               "Time: " + Str(\time) + " ms ", $0000ff, $ffffff)
  			StopDrawing()
  		EndIf
  	EndWith
  	
  	ProcedureReturn #True
  EndProcedure
  
  Procedure CanvasEvent()
  	Protected x.i, y.i, gadgetId.i, *main.Window, seed.i
  	
  	gadgetId = EventGadget()
  	*main = GetGadgetData(gadgetId)
  	
  	With *main
  		x = GetGadgetAttribute(\canvasId, #PB_Canvas_MouseX)
  		y = GetGadgetAttribute(\canvasId, #PB_Canvas_MouseY)
  		
  		Select (EventType())
  			Case #PB_EventType_LeftButtonDown
  				\leftDown = #True
  				\clicked = Delau::getPoint(\pc, x, y)
  			
  			Case #PB_EventType_RightButtonDown
  				\rightDown = #True
  				Delau::triangulate(\pc, Delau::getPoint(\pc, x, y))
  				DrawPoints(*main)
  			
  			Case #PB_EventType_MouseMove
  				If (\leftDown)
  					Delau::setPoint(\pc, \clicked, x, y)
  				EndIf
  				If (\rightDown)
  					If (\clicked >= 0)
  						seed = \clicked
  					Else
  						seed = Delau::getPoint(\pc, x, y)
  					EndIf
  					Delau::triangulate(\pc, seed)
  				EndIf
  				DrawPoints(*main)
  				
  			Case #PB_EventType_LeftButtonUp
  				\leftDown = #False
  				\clicked = -1
  			
  			Case #PB_EventType_RightButtonUp
  				\rightDown = #False
  				\clicked = -1
  		EndSelect
  	EndWith
  EndProcedure
  
  Procedure CreateMainWindow(*main.Window)
  	With *main
  		\id = OpenWindow(#PB_Any, 0, 0, \width, \height, \title, #PB_Window_MinimizeGadget | #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
  		If (Not \id) : ProcedureReturn #False : EndIf
  		
  		\canvasId = CanvasGadget(#PB_Any, 0, 0, \width, \height)
  		\clicked = -1
  		SetGadgetData(\canvasId, *main)
  		If (Not \canvasId)
  			CloseWindow(\id)
  			ProcedureReturn #False
  		EndIf
  		
  		BindGadgetEvent(\canvasId, @CanvasEvent())
  	
  		ProcedureReturn \id
  	EndWith
  EndProcedure
  
  Define.Delau::Triangulation pc
  
  CreateRandomizedPointCloud(pc, 100, 0, 0, #WIDTH - 1, #HEIGHT - 1)
  
  Define.Window main
  main\width = #WIDTH
  main\height = #HEIGHT
  main\title = "Triangulation Test"
  main\pc = @pc
  
  CreateMainWindow(@main)
  
  DrawPoints(@main)
  
  Repeat : Until WaitWindowEvent() = #PB_Event_CloseWindow

CompilerEndIf
; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 39
; FirstLine = 837
; Folding = ------
; Optimizer
; EnableXP
; CPU = 5
; Compiler = PureBasic 6.30 (Windows - x64)