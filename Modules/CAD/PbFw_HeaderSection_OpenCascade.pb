HeaderSection
CompilerIf #PB_Compiler_Backend <> #PB_Backend_C
  CompilerError "Dieser Code erfordert das PureBasic C-Backend!"
CompilerEndIf

; Hinweis: Damit der Linker die Funktionen findet, muss hier die vorkompilierte
; statische Bibliothek (.a / .lib) oder die Import-Library der DLL angegeben werden:
; ImportC "cwrapper_win.lib" : EndImport

HeaderSection
  #include <stdbool.h>
  #include <stdint.h>

  // ----------------------------------------
  // Handle-Typdefinitionen (alle als opake Pointer)
  // ----------------------------------------
  typedef void* gcCircle;
  typedef void* gcSurface;
  typedef void* gcTrimmedCurve;
  typedef void* gpAx1;
  typedef void* gpAx2;
  typedef void* gpAx3;
  typedef void* gpCirc;
  typedef void* gpDir;
  typedef void* gpPln;
  typedef void* gpPnt;
  typedef void* gpQuaternion;
  typedef void* gpTrsf;
  typedef void* gpVec;
  typedef void* BRepAdapterCurve;
  typedef void* BRepAdapterSurface;
  typedef void* BRepAlgoAPIBooleanOperation;
  typedef void* BRepAlgoAPICut;
  typedef void* BRepAlgoAPIFuse;
  typedef void* BRepBuilderAPIMakeEdge;
  typedef void* BRepBuilderAPIMakeWire;
  typedef void* BRepBuilderAPIMakeFace;
  typedef void* BRepBuilderAPIMakeShape;
  typedef void* BRepBuilderAPITransform;
  typedef void* BRepBuilder;
  typedef void* BRepFilletAPIMakeChamfer;
  typedef void* BRepFilletAPIMakeFillet;
  typedef void* BRepMeshIncrementalMesh;
  typedef void* BRepPrimAPIMakeBox;
  typedef void* BRepPrimAPIMakeCylinder;
  typedef void* BRepPrimAPIMakePrism;
  typedef void* BRepPrimAPIMakeRevol;
  typedef void* BRepPrimAPIMakeSphere;
  typedef void* GPropGProps;
  typedef void* GeomAdapterCurve;
  typedef void* GeomAdapterSurface;
  typedef void* GeomLPropSLProps;
  typedef void* GeomCurve;
  typedef void* ShapeIterator;
  typedef void* STEPControlWriter;
  typedef void* IGESControlWriter;
  typedef void* StlAPIWriter;
  typedef void* TopoDSCompound;
  typedef void* TopoDSEdge;
  typedef void* TopoDSWire;
  typedef void* TopoDSFace;
  typedef void* TopoDSShape;
  typedef void* TopoDSVertex;
  typedef void* TopExpExplorer;
  typedef void* TopLocLocation;
  typedef void* TopToolsListOfShape;
  typedef void* AISShape;
  typedef void* AISViewController;
  typedef void* GeomAbs_SurfaceType;
  typedef void* STEPControlStepModelType;
  typedef void* IGESControlIgesModelType;
  typedef void* TopAbsShapeEnum;

  // ----------------------------------------
  // OCC Viewer (jepalza)
  // ----------------------------------------
  int32_t  OCCViewer_Init(int32_t hwnd0, intptr_t* context, intptr_t* views);
  AISShape OCCViewer_Add(int32_t figura, int32_t* modo);
  int32_t  OCCViewer_Update(int32_t modo);
  AISShape OCCViewer_Mouse(int32_t mx, int32_t my, int32_t v1, int32_t v2, int32_t mb);
  int32_t  OCCViewer_Mouse3D(int32_t mx, int32_t my, double* xp, double* yp, double* zp);
  AISShape OCCViewer_Transform(AISShape* MyAISShape, gpPnt orig, gpPnt dest);
  void     OCCViewer_Demo(int32_t MyDemo);

  // ----------------------------------------
  // Viewer Events (raton y vistas) (jepalza)
  // ----------------------------------------
  AISViewController FLUSHView_Init(void);
  int32_t           FLUSHView_Free(AISViewController viewevents);
  int32_t           FLUSHView_Update(AISViewController viewevents, intptr_t* context, intptr_t* views);

  // ----------------------------------------
  // brep_builder.h
  // ----------------------------------------
  BRepBuilder             BRepBuilder_Init(void);
  void                    BRepBuilder_MakeCompound(BRepBuilder builder, TopoDSCompound res);
  void                    BRepBuilder_Add(BRepBuilder builder, TopoDSShape res, TopoDSShape shape);
  void                    BRepBuilder_Free(BRepBuilder builder);
  void                    BRepBuilderAPI_SetPrecision(double precision);
  BRepBuilderAPIMakeEdge  BRepBuilderAPIMakeEdge_InitWithGeomCurve(GeomCurve curve);
  TopoDSEdge              BRepBuilderAPIMakeEdge_ToTopoDSEdge(BRepBuilderAPIMakeEdge edge);
  void                    BRepBuilderAPIMakeEdge_Free(BRepBuilderAPIMakeEdge edge);

  BRepBuilderAPIMakeWire  BRepBuilderAPIMakeWire_Init(void);
  BRepBuilderAPIMakeWire  BRepBuilderAPIMakeWire_InitWithTopoDSEdge(TopoDSEdge edge);
  void                    BRepBuilderAPIMakeWire_AddEdge(BRepBuilderAPIMakeWire wire, TopoDSEdge edge);
  void                    BRepBuilderAPIMakeWire_AddWire(BRepBuilderAPIMakeWire makeWire, TopoDSWire wire);
  TopoDSWire              BRepBuilderAPIMakeWire_ToTopoDSWire(BRepBuilderAPIMakeWire wire);
  void                    BRepBuilderAPIMakeWire_Free(BRepBuilderAPIMakeWire wire);

  BRepBuilderAPIMakeFace  BRepBuilderAPIMakeFace_InitWithWire(TopoDSWire wire);
  TopoDSFace              BRepBuilderAPIMakeFace_ToTopoDSFace(BRepBuilderAPIMakeFace face);
  void                    BRepBuilderAPIMakeFace_Free(BRepBuilderAPIMakeFace face);
  TopoDSShape             BRepBuilderAPIMakeShape_Shape(BRepBuilderAPIMakeShape makeShape);
  BRepBuilderAPITransform BRepBuilderAPITransform_InitWithShapeTrsf(TopoDSShape shape, gpTrsf trsf);
  TopoDSShape             BRepBuilderAPITransform_Shape(BRepBuilderAPITransform breptrsf);
  void                    BRepBuilderAPITransform_Free(BRepBuilderAPITransform breptrsf);

  // ----------------------------------------
  // toptools_listofshape.h
  // ----------------------------------------
  TopToolsListOfShape TopToolsListOfShape_Init(void);
  void                TopToolsListOfShape_Free(TopToolsListOfShape list);
  TopoDSShape         TopToolsListOfShape_Append(TopToolsListOfShape list, TopoDSShape shape);
  void                TopToolsListOfShape_AppendList(TopToolsListOfShape list, TopToolsListOfShape other);
  intptr_t            TopToolsListOfShape_Extent(TopToolsListOfShape list);
  ShapeIterator       TopToolsListOfShape_Begin(TopToolsListOfShape list);

  ShapeIterator       ShapeIterator_Next(ShapeIterator iter);
  TopoDSShape         ShapeIterator_Shape(ShapeIterator iter);

  // ----------------------------------------
  // brepalgoapi.h
  // ----------------------------------------
  BRepAlgoAPIFuse             BRepAlgoAPIFuse_Init(void);
  void                        BRepAlgoAPIFuse_Free(BRepAlgoAPIFuse algo);
  BRepAlgoAPIBooleanOperation BRepAlgoAPIFuse_ToBooleanOperation(BRepAlgoAPIFuse algo);

  BRepAlgoAPICut              BRepAlgoAPICut_Init(void);
  void                        BRepAlgoAPICut_Free(BRepAlgoAPICut algo);
  BRepAlgoAPIBooleanOperation BRepAlgoAPICut_ToBooleanOperation(BRepAlgoAPICut algo);

  TopoDSShape                 BRepAlgoAPIBooleanOperation_Shape(BRepAlgoAPIBooleanOperation op);
  void                        BRepAlgoAPIBooleanOperation_SetTools(BRepAlgoAPIBooleanOperation op, TopToolsListOfShape list);
  void                        BRepAlgoAPIBooleanOperation_SetArguments(BRepAlgoAPIBooleanOperation op, TopToolsListOfShape list);
  void                        BRepAlgoAPIBooleanOperation_Build(BRepAlgoAPIBooleanOperation op);
  void                        BRepAlgoAPIBooleanOperation_Free(BRepAlgoAPIBooleanOperation op);

  // ----------------------------------------
  // brepfilletapi.h
  // ----------------------------------------
  BRepFilletAPIMakeFillet  BRepFilletAPIMakeFillet_Init(TopoDSShape shape);
  void                     BRepFilletAPIMakeFillet_Add(BRepFilletAPIMakeFillet fillet, TopoDSEdge edge, double radius);
  TopoDSShape              BRepFilletAPIMakeFillet_Shape(BRepFilletAPIMakeFillet fillet);
  void                     BRepFilletAPIMakeFillet_Free(BRepFilletAPIMakeFillet fillet);

  BRepFilletAPIMakeChamfer BRepFilletAPIMakeChamfer_Init(TopoDSShape shape);
  void                     BRepFilletAPIMakeChamfer_Add(BRepFilletAPIMakeChamfer f, TopoDSEdge e, double radius);
  TopoDSShape              BRepFilletAPIMakeChamfer_Shape(BRepFilletAPIMakeChamfer f);
  void                     BRepFilletAPIMakeChamfer_Free(BRepFilletAPIMakeChamfer f);

  // ----------------------------------------
  // brepgprop.h
  // ----------------------------------------
  void BRepGProp_SurfaceProperties(TopoDSShape shape, GPropGProps sprops, bool skipShared, bool useTriangulation);
  void BRepGProp_LinearProperties(TopoDSShape shape, GPropGProps sprops, bool skipShared, bool useTriangulation);

  // ----------------------------------------
  // brepmesh.h
  // ----------------------------------------
  BRepMeshIncrementalMesh BRepMeshIncrementalMesh_Init(TopoDSShape shape, double linearDefl, bool isRelative, double angularDefl, bool isParallel);
  void                    BRepMeshIncrementalMesh_Free(BRepMeshIncrementalMesh mesh);

  // ----------------------------------------
  // brepprimapi.h
  // ----------------------------------------
  BRepPrimAPIMakeRevol    BRepPrimAPIMakeRevol_Init(TopoDSFace face, gpAx1 axis, double degrees);
  TopoDSShape             BRepPrimAPIMakeRevol_Shape(BRepPrimAPIMakeRevol makeRevol);
  void                    BRepPrimAPIMakeRevol_Free(BRepPrimAPIMakeRevol makeRevol);

  BRepPrimAPIMakePrism    BRepPrimAPIMakePrism_Init(TopoDSFace face, gpVec vec);
  TopoDSShape             BRepPrimAPIMakePrism_Shape(BRepPrimAPIMakePrism makePrism);
  void                    BRepPrimAPIMakePrism_Free(BRepPrimAPIMakePrism makePrism);

  BRepPrimAPIMakeCylinder BRepPrimAPIMakeCylinder_Init(gpAx2 position, double radius, double height);
  TopoDSShape             BRepPrimAPIMakeCylinder_Shape(BRepPrimAPIMakeCylinder makeCylinder);
  void                    BRepPrimAPIMakeCylinder_Free(BRepPrimAPIMakeCylinder makeCylinder);

  BRepPrimAPIMakeSphere   BRepPrimAPIMakeSphere_Init(gpAx2 position, double radius);
  TopoDSShape             BRepPrimAPIMakeSphere_Shape(BRepPrimAPIMakeSphere makeSphere);
  void                    BRepPrimAPIMakeSphere_Free(BRepPrimAPIMakeSphere makeSphere);

  BRepPrimAPIMakeBox      BRepPrimAPIMakeBox_Init(gpAx2 position, double dx, double dy, double dz);
  TopoDSShape             BRepPrimAPIMakeBox_Shape(BRepPrimAPIMakeBox makeBox);

  void                    BRepPrimAPIMakeBox_Free(BRepPrimAPIMakeBox makeBox);
  
  // ----------------------------------------
  // breptools.h
  // ----------------------------------------
  void BRepTools_UVBounds(TopoDSFace face, double umin, double umax, double vmin, double vmax);
  // ----------------------------------------
  // brep_adapter.h
  // ----------------------------------------
  BRepAdapterCurve    BRepAdapterCurve_Init(TopoDSEdge edge);
  bool                BRepAdapterCurve_IsLine(BRepAdapterCurve curve);
  bool                BRepAdapterCurve_IsCircle(BRepAdapterCurve curve);
  bool                BRepAdapterCurve_IsEllipse(BRepAdapterCurve curve);
  gpCirc              BRepAdapterCurve_ToCircle(BRepAdapterCurve curve);
  BRepAdapterSurface  BRepAdapterSurface_Init(TopoDSFace face);
  BRepAdapterSurface  BRepAdapterSurface_InitRestriction(TopoDSFace face, bool restriction);
  gpPln               BRepAdapterSurface_Plane(BRepAdapterSurface surface);
  gpDir               BRepAdapterSurface_Direction(BRepAdapterSurface surface);
  GeomAbs_SurfaceType BRepAdapterSurface_Type(BRepAdapterSurface surface);
  void                BRepAdapterSurface_Free(BRepAdapterSurface surface);
  // ----------------------------------------
  // brep_tool.h
  // ----------------------------------------
  gcSurface BRepTool_Surface(TopoDSFace face);
  void      GCSurface_Free(gcSurface surface);
  gpPnt     BRepTool_Pnt(TopoDSVertex vertex);
  // ----------------------------------------
  // gcpnts.h
  // ----------------------------------------
  double CurveLength(BRepAdapterCurve c);
  // ----------------------------------------
  // geomlprop_slprops.h
  // ----------------------------------------
  GeomLPropSLProps GeomLPropSLProps_Init(gcSurface surface, double umin, double vmin, double n, double res);
  gpDir            GeomLPropsSLProps_Normal(GeomLPropSLProps props);
  void             GeomLPropSLProps_Free(GeomLPropSLProps props);
  // ----------------------------------------
  // geom_adapter.h
  // ----------------------------------------
  GeomAdapterSurface GeomAdapterSurface_Init(gcSurface surface);
  void               GeomAdapterSurface_Free(GeomAdapterSurface surface);
  bool               GeomAdapterSurface_IsConical(GeomAdapterSurface surface);
  bool               GeomAdapterSurface_IsCylindrical(GeomAdapterSurface surface);
  bool               GeomAdapterSurface_IsPlanar(GeomAdapterSurface surface);
  // ----------------------------------------
  // geom_curve.h
  // ----------------------------------------
  gcTrimmedCurve gcMakeCircle(gpAx2 center, double radius);
  gcTrimmedCurve gcMakeArcOfCircle(gpCirc circles, gpPnt pt1, gpPnt pt2, bool sense);
  gcTrimmedCurve gcMakeArcOfCirclePts(gpPnt pt1, gpPnt pt2, gpPnt pt3);
  gcTrimmedCurve gcMakeSegment(gpPnt start, gpPnt end);
  void           gcTrimmedCurve_Free(gcTrimmedCurve arc);
  GeomCurve      gcTrimmedCurve_ToGeomCurve(gcTrimmedCurve curve);
  // ----------------------------------------
  // gprop.h
  // ----------------------------------------
  GPropGProps GPropGProps_Init(void);
  void        GPropGProps_Free(GPropGProps props);
  double      GPropGProps_Mass(GPropGProps props);
  gpPnt       GPropGProps_CentreOfMass(GPropGProps props);
  // ----------------------------------------
  // gp_ax1.h
  // ----------------------------------------
  gpAx1 gpAx1_Init(gpPnt origin, gpDir dirs);
  gpDir gpAx1_Direction(gpAx1 axis);
  void  gpAx1_Free(gpAx1 axis);
  // ----------------------------------------
  // gp_ax2.h
  // ----------------------------------------
  gpAx2 gpAx2_Init(gpPnt origin, gpDir normal, gpDir xAxis);
  void  gpAx2_Free(gpAx2 axis);
  // ----------------------------------------
  // gp_ax3.h
  // ----------------------------------------
  gpAx3 gpAx3_Init(gpPnt origin, gpDir normal, gpDir xDir);
  gpDir gpAx3_XDirection(gpAx3 coord);
  gpDir gpAx3_YDirection(gpAx3 coord);
  gpDir gpAx3_Direction(gpAx3 coord);
  gpPnt gpAx3_Location(gpAx3 coord);
  void  gpAx3_Rotate(gpAx3 coord, gpAx1 axis, double angle);
  gpAx3 gpAx3_Translated(gpAx3 coord, gpVec vec);
  void  gpAx3_Free(gpAx3 coord);
  // ----------------------------------------
  // gp_circ.h
  // ----------------------------------------
  gpCirc gpCirc_Init(gpAx2 center, double radius);
  double gpCirc_Radius(gpCirc circles);
  gpPnt  gpCirc_Location(gpCirc circles);
  void   gpCirc_Free(gpCirc circles);
  // ----------------------------------------
  // gp_dir.h
  // ----------------------------------------
  gpDir  gpDir_Init(double x, double y, double z);
  gpDir  gpDir_InitVec(gpVec vector);
  void   gpDir_Free(gpDir dirs);
  double gpDir_X(gpDir dirs);
  double gpDir_Y(gpDir dirs);
  double gpDir_Z(gpDir dirs);
  double gpDir_Dot(gpDir dirs, gpDir other);
  bool   gpDir_IsEqual(gpDir dirs, gpDir other);
  bool   gpDir_IsParallel(gpDir dirs, gpDir other);
  // ----------------------------------------
  // gp_pln.h
  // ----------------------------------------
  gpPln gpPln_Init(void);
  gpPln gpPln_InitAx3(gpAx3 coord);
  gpPln gpPln_InitPntDir(gpPnt origin, gpDir dirs);
  gpAx1 gpPln_Axis(gpPln plane);
  gpAx3 gpPln_Position(gpPln plane);
  bool  gpPln_ContainsPoint(gpPln plane, gpPnt points);
  void  gpPln_Free(gpPln plane);
  // ----------------------------------------
  // gp_pnt.h (Punkt-Funktionen)
  // ----------------------------------------
  ; Erweiterte Punkt- und Transformations-Funktionen für gp_pnt wurden für das Header-Segment definiert.
  ;EndIf

EndHeaderSection

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 197
; FirstLine = 275
; Folding = -
; EnableXP
; DPIAware