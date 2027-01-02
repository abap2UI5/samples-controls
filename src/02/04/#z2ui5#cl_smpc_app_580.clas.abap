" @keywords flexiblecolumnlayout flexible column layout sap.f flexiblecolumnlayoutwithtwocolumnstart dynamicpage dynamicpagetitle title table overflowtoolbar toolbarspacer
" @summary Flexible Column Layout as an app with routing that starts with two initial columns.
" @origin sap.f.sample.FlexibleColumnLayoutWithTwoColumnStart - https://sdk.openui5.org/entity/sap.f.FlexibleColumnLayout/sample/sap.f.sample.FlexibleColumnLayoutWithTwoColumnStart (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_580 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_product,
        productid     TYPE string,
        name          TYPE string,
        maincategory  TYPE string,
        category      TYPE string,
        suppliername  TYPE string,
        productpicurl TYPE string,
        description   TYPE string,
        price         TYPE p LENGTH 9 DECIMALS 2,
        currencycode  TYPE string,
      END OF ty_s_product.
    TYPES ty_t_product TYPE STANDARD TABLE OF ty_s_product WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_supplier,
        text TYPE string,
      END OF ty_s_supplier.
    TYPES ty_t_supplier TYPE STANDARD TABLE OF ty_s_supplier WITH DEFAULT KEY.

    DATA t_products  TYPE ty_t_product.
    DATA t_rows      TYPE ty_t_product.
    DATA t_suppliers TYPE ty_t_supplier.

    " the FlexibleColumnLayout state the router drives in the original; this
    " sample navigates to a fixed product on start, so it opens on two columns
    DATA layout      TYPE string VALUE `TwoColumnsMidExpanded`.
    DATA total_count TYPE i.

    " the product the mid column shows and the supplier the end column shows
    DATA d_name          TYPE string.
    DATA d_productid     TYPE string.
    DATA d_maincategory  TYPE string.
    DATA d_category      TYPE string.
    DATA d_suppliername  TYPE string.
    DATA d_productpicurl TYPE string.
    DATA d_description   TYPE string.
    DATA d_price         TYPE string.
    DATA dd_text         TYPE string.

  PROTECTED SECTION.
    DATA client     TYPE REF TO /z2ui5/if_client.
    DATA descending TYPE abap_bool.

    " the router state the original keeps (currentRouteName + the route's
    " arguments): the original routes by INDEX into the mock collections
    DATA route       TYPE string VALUE `list`.
    DATA product_ix  TYPE i.
    DATA supplier_ix TYPE i.

    METHODS view_display.
    METHODS detail_bind IMPORTING productid TYPE string.
    METHODS on_event.
    METHODS hash_apply IMPORTING hash TYPE string.
    METHODS end_page_show.
    METHODS rows_sort.
    METHODS hash_push IMPORTING check_replace TYPE abap_bool OPTIONAL.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_580 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
      FIELD-SYMBOLS <temp1> LIKE LINE OF t_products.
      DATA temp2 LIKE sy-tabix.
      DATA hash_start TYPE /z2ui5/if_client=>ty_s_get-s_config-hash.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      t_rows = t_products.
      rows_sort( ).
      total_count = lines( t_products ).
      " FlexibleColumnLayout.controller's onInit: navTo( 'detail' ) with a fixed
      " product, in order to display two columns initially
      product_ix = 95.
      route      = `detail`.
      temp2 = sy-tabix.
      READ TABLE t_products INDEX product_ix + 1 ASSIGNING <temp1>.
      sy-tabix = temp2.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      detail_bind( <temp1>-productid ).
      hash_start = client->get( )-s_config-hash.
      IF hash_start IS INITIAL OR hash_start = `#`.
        hash_push( ).
      ENDIF.
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    " the router also matches a deep link / reload (`#/detail/1/
    " TwoColumnsMidExpanded`): the live hash rides in s_config-hash on every
    " request; applying it is idempotent, so a rebuild whose hash matches the
    " state simply re-derives it
    DATA hash TYPE /z2ui5/if_client=>ty_s_get-s_config-hash.
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp3 TYPE string_table.
    DATA fcl TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA detail TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA detail_title TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA sections TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA end_column TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp5 TYPE string_table.
    DATA temp7 TYPE string_table.
    hash = client->get( )-s_config-hash.
    IF hash IS NOT INITIAL AND hash <> `#`.
      hash_apply( hash ).
    ENDIF.

    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    CLEAR temp3.
    INSERT `${$parameters>/isNavigationArrow}` INTO TABLE temp3.
    INSERT `${$parameters>/layout}` INTO TABLE temp3.
    fcl = view->ele( n = `View` ns = `mvc`
        )->a( n = `height`     v = `100%`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:f`    v = `sap.f`
        )->a( n = `xmlns:form` v = `sap.ui.layout.form`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns:uxap` v = `sap.uxap`

        )->ele( n = `FlexibleColumnLayout` ns = `f`
            )->a( n = `id`               v = `fcl`
            )->a( n = `backgroundDesign` v = `Translucent`
            " the original wires stateChange to onStateChanged: only a layout
            " change by a NAVIGATION ARROW replace-navTo's the URL - the flag
            " and the new layout travel with the event, the backend guards on it
            )->a( n = `stateChange`      v = client->_event( val = `STATE_CHANGED` t_arg = temp3 )
            )->a( n = `layout`           v = client->_bind( layout ) ).

    " List.view.xml
    fcl->ele( n = `beginColumnPages` ns = `f`
        )->ele( n = `DynamicPage` ns = `f`
            )->a( n = `id`                       v = `dynamicPageId`
            )->a( n = `toggleHeaderOnTitleClick` v = `false`

            )->ele( n = `title` ns = `f`
                )->ele( n = `DynamicPageTitle` ns = `f`
                    )->ele( n = `heading` ns = `f`
                        )->tag( `Title`
                            )->a( n = `text` v = |Products (\{{ client->_bind_path( total_count ) }\})|

                    )->end(
                )->end(
            )->end(
            )->ele( n = `content` ns = `f`
                )->ele( `Table`
                    )->a( n = `id`        v = `productsTable`
                    )->a( n = `mode`      v = `SingleSelectMaster`
                    )->a( n = `inset`     v = `false`
                    )->a( n = `class`     v = `sapFDynamicPageAlignContent`
                    )->a( n = `width`     v = `auto`
                    )->a( n = `items`     v = client->_bind( t_rows )
                    )->a( n = `itemPress` v = client->_event( val = `LIST_ITEM` arg = `${$parameters>/listItem}.getBindingContext().getProperty('PRODUCTID')` )

                    )->ele( `headerToolbar`
                        )->ele( `OverflowToolbar`
                            )->tag( `ToolbarSpacer`
                            )->tag( `SearchField`
                                )->a( n = `width`  v = `17.5rem`
                                )->a( n = `search` v = client->_event( val = `SEARCH` arg = `${$parameters>/query}` )
                            )->tag( `OverflowToolbarButton`
                                )->a( n = `icon`    v = `sap-icon://add`
                                )->a( n = `type`    v = `Transparent`
                                )->a( n = `tooltip` v = `Add`
                                )->a( n = `press`   v = client->_event( `ADD` )
                            )->tag( `OverflowToolbarButton`
                                )->a( n = `icon`    v = `sap-icon://sort`
                                )->a( n = `type`    v = `Transparent`
                                )->a( n = `tooltip` v = `Sort`
                                )->a( n = `press`   v = client->_event( `SORT` )

                        )->end(
                    )->end(
                    )->ele( `columns`
                        )->ele( `Column`
                            )->a( n = `width` v = `12em`

                            )->tag( `Text`
                                )->a( n = `text` v = `Product`

                        )->end(
                        )->ele( `Column`
                            )->a( n = `hAlign` v = `End`

                            )->tag( `Text`
                                )->a( n = `text` v = `Price`

                        )->end(
                    )->end(
                    )->ele( `items`
                        )->ele( `ColumnListItem`
                            )->a( n = `type` v = `Navigation`

                            )->ele( `cells`
                                )->tag( `ObjectIdentifier`
                                    )->a( n = `title` v = `{NAME}`
                                    )->a( n = `text`  v = `{PRODUCTID}`
                                )->tag( `ObjectNumber`
                                    )->a( n = `number` v = |\{ parts:[\{path:'PRICE'\},\{path:'CURRENCYCODE'\}], type:'sap.ui.model.type.Currency', formatOptions:\{showMeasure:false\} \}|
                                    )->a( n = `unit`   v = `{CURRENCYCODE}`

                            )->end(
                        )->end(
                    )->end(
                )->end(
            )->end(
            )->ele( n = `footer` ns = `f`
                )->ele( `OverflowToolbar`
                    )->tag( `ToolbarSpacer`
                    )->tag( `Button`
                        )->a( n = `type` v = `Accept`
                        )->a( n = `text` v = `Accept`
                    )->tag( `Button`
                        )->a( n = `type` v = `Reject`
                        )->a( n = `text` v = `Reject`

                )->end(
            )->end(
        )->end(
    )->end( ).

    " Detail.view.xml - the ObjectPage of the mid column
    detail = fcl->ele( n = `midColumnPages` ns = `f`
        )->ele( n = `ObjectPageLayout` ns = `uxap`
            )->a( n = `id`                          v = `ObjectPageLayout`
            )->a( n = `showTitleInHeaderContent`    v = `true`
            )->a( n = `alwaysShowContentHeader`     v = `false`
            )->a( n = `preserveHeaderStateOnScroll` v = `false`
            )->a( n = `headerContentPinnable`       v = `true`
            )->a( n = `isChildPage`                 v = `true`
            )->a( n = `upperCaseAnchorBar`          v = `false` ).

    detail_title = detail->ele( n = `headerTitle` ns = `uxap`
        )->ele( n = `ObjectPageDynamicHeaderTitle` ns = `uxap` ).

    detail_title->ele( n = `expandedHeading` ns = `uxap`
        )->tag( `Title`
            )->a( n = `text`     v = client->_bind( d_name )
            )->a( n = `wrapping` v = `true`
            )->a( n = `class`    v = `sapUiSmallMarginEnd`

    )->end(
        )->ele( n = `snappedHeading` ns = `uxap`
            )->ele( `FlexBox`
                )->a( n = `wrap`         v = `Wrap`
                )->a( n = `fitContainer` v = `true`
                )->a( n = `alignItems`   v = `Center`

                )->ele( `FlexBox`
                    )->a( n = `wrap`         v = `NoWrap`
                    )->a( n = `fitContainer` v = `true`
                    )->a( n = `alignItems`   v = `Center`
                    )->a( n = `class`        v = `sapUiTinyMarginEnd`

                    )->tag( `Avatar`
                        )->a( n = `src`          v = client->_bind( d_productpicurl )
                        )->a( n = `displaySize`  v = `S`
                        )->a( n = `displayShape` v = `Square`
                    )->tag( `Title`
                        )->a( n = `text`     v = client->_bind( d_name )
                        )->a( n = `wrapping` v = `true`
                        )->a( n = `class`    v = `sapUiTinyMarginEnd`

                )->end(
            )->end(
        )->end(
        )->ele( n = `navigationActions` ns = `uxap`
            )->tag( `OverflowToolbarButton`
                )->a( n = `id`      v = `enterFullScreenBtn`
                )->a( n = `type`    v = `Transparent`
                )->a( n = `icon`    v = `sap-icon://full-screen`
                )->a( n = `tooltip` v = `Enter Full Screen Mode`
                )->a( n = `visible` v = |\{= ${ client->_bind( layout ) }.indexOf('TwoColumns') === 0 \|\| ${ client->_bind( layout ) }.indexOf('EndHidden') > 0 \}|
                )->a( n = `press`   v = client->_event( `MID_FULL_SCREEN` )
            )->tag( `OverflowToolbarButton`
                )->a( n = `id`      v = `exitFullScreenBtn`
                )->a( n = `type`    v = `Transparent`
                )->a( n = `icon`    v = `sap-icon://exit-full-screen`
                )->a( n = `tooltip` v = `Exit Full Screen Mode`
                )->a( n = `visible` v = |\{= ${ client->_bind( layout ) } === 'MidColumnFullScreen' \}|
                )->a( n = `press`   v = client->_event( `MID_EXIT_FULL_SCREEN` )
            )->tag( `OverflowToolbarButton`
                )->a( n = `type`    v = `Transparent`
                )->a( n = `icon`    v = `sap-icon://decline`
                )->a( n = `tooltip` v = `Close middle column`
                )->a( n = `visible` v = |\{= ${ client->_bind( layout ) }.indexOf('TwoColumns') === 0 \|\| ${ client->_bind( layout ) }.indexOf('EndHidden') > 0 \|\| ${ client->_bind( layout ) } === 'MidColumnFullScreen' \}|
                )->a( n = `press`   v = client->_event( `MID_CLOSE` )

        )->end(
        )->ele( n = `actions` ns = `uxap`
            )->tag( `Button`
                )->a( n = `text` v = `Edit`
                )->a( n = `type` v = `Emphasized`
            )->tag( `Button`
                )->a( n = `text` v = `Delete`
                )->a( n = `type` v = `Transparent`
            )->tag( `Button`
                )->a( n = `text` v = `Copy`
                )->a( n = `type` v = `Transparent`
            )->tag( `Button`
                )->a( n = `text` v = `Toggle Footer`
                )->a( n = `type` v = `Transparent`
            )->tag( `Button`
                )->a( n = `icon`    v = `sap-icon://action`
                )->a( n = `tooltip` v = `Share`
                )->a( n = `type`    v = `Transparent`

        )->end(
    )->end( ).

    detail->ele( n = `headerContent` ns = `uxap`
        )->ele( `FlexBox`
            )->a( n = `wrap`         v = `Wrap`
            )->a( n = `fitContainer` v = `true`
            )->a( n = `alignItems`   v = `Stretch`

            )->tag( `Avatar`
                )->a( n = `src`          v = client->_bind( d_productpicurl )
                )->a( n = `displaySize`  v = `L`
                )->a( n = `displayShape` v = `Square`
                )->a( n = `class`        v = `sapUiTinyMarginEnd`
            )->ele( `VBox`
                )->a( n = `justifyContent` v = `Center`
                )->a( n = `class`          v = `sapUiSmallMarginEnd`

                )->tag( `Label`
                    )->a( n = `text` v = `Main Category`
                )->tag( `Text`
                    )->a( n = `text` v = client->_bind( d_maincategory )

            )->end(
            )->ele( `VBox`
                )->a( n = `justifyContent` v = `Center`
                )->a( n = `class`          v = `sapUiSmallMarginEnd`

                )->tag( `Label`
                    )->a( n = `text` v = `Subcategory`
                )->tag( `Text`
                    )->a( n = `text` v = client->_bind( d_category )

            )->end(
            )->ele( `VBox`
                )->a( n = `justifyContent` v = `Center`
                )->a( n = `class`          v = `sapUiSmallMarginEnd`

                )->tag( `Label`
                    )->a( n = `text` v = `Price`
                )->tag( `ObjectNumber`
                    )->a( n = `number`     v = client->_bind( d_price )
                    )->a( n = `emphasized` v = `false`

            )->end(
        )->end(
    )->end( ).

    sections = detail->ele( n = `sections` ns = `uxap` ).

    sections->ele( n = `ObjectPageSection` ns = `uxap`
        )->a( n = `title` v = `General Information`

        )->ele( n = `subSections` ns = `uxap`
            )->ele( n = `ObjectPageSubSection` ns = `uxap`

                )->ele( n = `blocks` ns = `uxap`
                    )->ele( n = `SimpleForm` ns = `form`
                        )->a( n = `maxContainerCols` v = `2`
                        )->a( n = `editable`         v = `false`
                        )->a( n = `layout`           v = `ResponsiveGridLayout`
                        )->a( n = `labelSpanL`       v = `12`
                        )->a( n = `labelSpanM`       v = `12`
                        )->a( n = `emptySpanL`       v = `0`
                        )->a( n = `emptySpanM`       v = `0`
                        )->a( n = `columnsL`         v = `1`
                        )->a( n = `columnsM`         v = `1`

                        )->ele( n = `content` ns = `form`
                            )->tag( `Label`
                                )->a( n = `text` v = `Product ID`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( d_productid )
                            )->tag( `Label`
                                )->a( n = `text` v = `Description`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( d_description )
                            )->tag( `Label`
                                )->a( n = `text` v = `Supplier`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( d_suppliername )

                        )->end(
                    )->end(
                )->end(
            )->end(
        )->end(
    )->end( ).

    sections->ele( n = `ObjectPageSection` ns = `uxap`
        )->a( n = `title` v = `Suppliers`

        )->ele( n = `subSections` ns = `uxap`
            )->ele( n = `ObjectPageSubSection` ns = `uxap`

                )->ele( n = `blocks` ns = `uxap`
                    )->ele( `Table`
                        )->a( n = `id`        v = `suppliersTable`
                        )->a( n = `mode`      v = `SingleSelectMaster`
                        )->a( n = `items`     v = client->_bind( t_suppliers )
                        )->a( n = `itemPress` v = client->_event( val = `SUPPLIER_ITEM` arg = `${$parameters>/listItem}.getBindingContext().getProperty('TEXT')` )

                        )->ele( `columns`
                            )->tag( `Column`

                        )->end(
                        )->ele( `items`
                            )->ele( `ColumnListItem`
                                )->a( n = `type` v = `Navigation`

                                )->ele( `cells`
                                    )->tag( `ObjectIdentifier`
                                        )->a( n = `text` v = `{TEXT}`

                                )->end(
                            )->end(
                        )->end(
                    )->end(
                )->end(
            )->end(
        )->end(
    )->end( ).

    " DetailDetail.view.xml and AboutPage.view.xml - the end column
    end_column = fcl->ele( n = `endColumnPages` ns = `f` ).

    end_column->ele( n = `DynamicPage` ns = `f`
        )->a( n = `id`                       v = `supplierPage`
        )->a( n = `toggleHeaderOnTitleClick` v = `false`

        )->ele( n = `title` ns = `f`
            )->ele( n = `DynamicPageTitle` ns = `f`

                )->ele( n = `heading` ns = `f`
                    )->ele( `FlexBox`
                        )->a( n = `wrap`         v = `Wrap`
                        )->a( n = `fitContainer` v = `true`
                        )->a( n = `alignItems`   v = `Center`

                        )->tag( `Title`
                            )->a( n = `text`     v = client->_bind( dd_text )
                            )->a( n = `wrapping` v = `true`
                            )->a( n = `class`    v = `sapUiTinyMarginEnd`

                    )->end(
                )->end(
                )->ele( n = `navigationActions` ns = `f`
                    )->tag( `OverflowToolbarButton`
                        )->a( n = `type`    v = `Transparent`
                        )->a( n = `icon`    v = `sap-icon://full-screen`
                        )->a( n = `tooltip` v = `Enter Full Screen Mode`
                        )->a( n = `visible` v = |\{= ${ client->_bind( layout ) } !== 'EndColumnFullScreen' \}|
                        )->a( n = `press`   v = client->_event( `END_FULL_SCREEN` )
                    )->tag( `OverflowToolbarButton`
                        )->a( n = `type`    v = `Transparent`
                        )->a( n = `icon`    v = `sap-icon://exit-full-screen`
                        )->a( n = `tooltip` v = `Exit Full Screen Mode`
                        )->a( n = `visible` v = |\{= ${ client->_bind( layout ) } === 'EndColumnFullScreen' \}|
                        )->a( n = `press`   v = client->_event( `END_EXIT_FULL_SCREEN` )
                    )->tag( `OverflowToolbarButton`
                        )->a( n = `type`    v = `Transparent`
                        )->a( n = `icon`    v = `sap-icon://decline`
                        )->a( n = `tooltip` v = `Close end column`
                        )->a( n = `press`   v = client->_event( `END_CLOSE` )

                )->end(
            )->end(
        )->end(
        )->ele( n = `content` ns = `f`
            )->tag( `Link`
                )->a( n = `text`  v = `Navigate to next page...`
                )->a( n = `press` v = client->_event( `ABOUT` )

        )->end(
    )->end( ).

    end_column->ele( n = `DynamicPage` ns = `f`
        )->a( n = `id`                       v = `aboutPage`
        )->a( n = `toggleHeaderOnTitleClick` v = `false`

        )->ele( n = `title` ns = `f`
            )->ele( n = `DynamicPageTitle` ns = `f`
                )->ele( n = `heading` ns = `f`
                    )->tag( `Title`
                        )->a( n = `text` v = `About supplier`

                )->end(
                )->ele( n = `navigationActions` ns = `f`
                    )->tag( `OverflowToolbarButton`
                        )->a( n = `type`    v = `Transparent`
                        )->a( n = `icon`    v = `sap-icon://decline`
                        )->a( n = `tooltip` v = `Close about page`
                        " AboutPage.controller's handleClose is
                        " window.history.go(-1): one real step back - the
                        " hash change then round-trips as HASH_CHANGED
                        )->a( n = `press`   v = client->follow_up_action( client->cs_event-hash_back )

                )->end(
            )->end(
        )->end(
    )->end( ).

    client->view_display( view->stringify( ) ).
    " Component.js: oProductsModel.setSizeLimit(1000) - the collection is 123 rows
    " and the JSONModel caps a bound aggregation at 100, so the table would stop 23
    " rows short of the count its own title reports
    CLEAR temp5.
    INSERT `1000` INTO TABLE temp5.
    INSERT client->cs_view-main INTO TABLE temp5.
    client->follow_up_action( val   = client->cs_event-set_size_limit
                              t_arg = temp5 ).

    " the original's router, app-owned: the hash carries the route the way
    " the manifest patterns spell it, and a hash change the app did not
    " write (browser Back/Forward, a manual edit) round-trips as
    " HASH_CHANGED. Re-asserted per render - it dies with an app switch
    CLEAR temp7.
    INSERT `HASH_CHANGED` INTO TABLE temp7.
    client->follow_up_action( val   = client->cs_event-hash_attach_changed
                              t_arg = temp7 ).

    " a rebuilt end column is back on its first page
    IF route = `page2`.
      end_page_show( ).
    ENDIF.

  ENDMETHOD.


  METHOD detail_bind.

    " Detail.controller's bindElement( '/ProductCollection/<n>' ) - the relative
    " bindings of the original resolve against the bound element, the port folds
    " them to root-seeded fields (app 229 idiom)
    " IS ASSIGNED, not sy-subrc: a SUCCESSFUL dynamic ASSIGN does not reset
    " sy-subrc on every release (abap2UI5 #1937)
    FIELD-SYMBOLS <product> TYPE /z2ui5/cl_smpc_app_580=>ty_s_product.
    READ TABLE t_products WITH KEY productid = productid ASSIGNING <product>.
    IF <product> IS NOT ASSIGNED.
      RETURN.
    ENDIF.
    d_name          = <product>-name.
    d_productid     = <product>-productid.
    d_maincategory  = <product>-maincategory.
    d_category      = <product>-category.
    d_suppliername  = <product>-suppliername.
    d_productpicurl = <product>-productpicurl.
    d_description   = <product>-description.
    d_price         = |{ <product>-currencycode } { <product>-price }|.

  ENDMETHOD.


  METHOD on_event.
        DATA temp9 LIKE sy-subrc.
          DATA temp10 LIKE sy-subrc.
        DATA temp11 TYPE string.
        DATA temp12 LIKE sy-subrc.
          DATA temp13 LIKE sy-subrc.
        DATA temp14 TYPE string.
        DATA query TYPE string.
          DATA temp15 TYPE /z2ui5/cl_smpc_app_580=>ty_t_product.
          DATA product LIKE LINE OF t_products.
        DATA temp1 TYPE xsdboolean.

    CASE client->get_event( ).

      WHEN `LIST_ITEM`.
        " onListItemPress: navTo('detail') - the helper's next state for
        " level 1 opens the mid column, the route carries the product INDEX
        detail_bind( client->get_event_arg( ) ).
        READ TABLE t_products WITH KEY productid = client->get_event_arg( ) TRANSPORTING NO FIELDS.
        temp9 = sy-subrc.
        IF temp9 = 0.
          READ TABLE t_products WITH KEY productid = client->get_event_arg( ) TRANSPORTING NO FIELDS.
          IF sy-subrc = 0.
            temp10 = sy-tabix.
          ELSE.
            temp10 = 0.
          ENDIF.
          product_ix = temp10 - 1.
        ENDIF.
        route  = `detail`.
        CASE layout.
          WHEN `TwoColumnsBeginExpanded`.
            temp11 = layout.
          WHEN OTHERS.
            temp11 = `TwoColumnsMidExpanded`.
        ENDCASE.
        layout = temp11.
        hash_push( ).

      WHEN `SUPPLIER_ITEM`.
        " handleItemPress: navTo('detailDetail') - level 2 opens the end column
        dd_text = client->get_event_arg( ).
        READ TABLE t_suppliers WITH KEY text = dd_text TRANSPORTING NO FIELDS.
        temp12 = sy-subrc.
        IF temp12 = 0.
          READ TABLE t_suppliers WITH KEY text = dd_text TRANSPORTING NO FIELDS.
          IF sy-subrc = 0.
            temp13 = sy-tabix.
          ELSE.
            temp13 = 0.
          ENDIF.
          supplier_ix = temp13 - 1.
        ENDIF.
        route  = `detailDetail`.
        CASE layout.
          WHEN `ThreeColumnsEndExpanded`.
            temp14 = layout.
          WHEN `MidColumnFullScreen`.
            temp14 = `EndColumnFullScreen`.
          WHEN OTHERS.
            temp14 = `ThreeColumnsMidExpanded`.
        ENDCASE.
        layout = temp14.
        hash_push( ).
        end_page_show( ).

      WHEN `ABOUT`.
        " handleAboutPress: navTo('page2') - the about page, full screen in
        " the end column
        route  = `page2`.
        layout = `EndColumnFullScreen`.
        hash_push( ).
        end_page_show( ).

      WHEN `MID_FULL_SCREEN`.
        route  = `detail`.
        layout = `MidColumnFullScreen`.
        hash_push( ).

      WHEN `MID_EXIT_FULL_SCREEN`.
        route  = `detail`.
        layout = `TwoColumnsMidExpanded`.
        hash_push( ).

      WHEN `MID_CLOSE`.
        " handleClose: navTo('list') - the ':layout:' route
        route  = `list`.
        layout = `OneColumn`.
        hash_push( ).

      WHEN `END_FULL_SCREEN`.
        route  = `detailDetail`.
        layout = `EndColumnFullScreen`.
        hash_push( ).

      WHEN `END_EXIT_FULL_SCREEN`.
        route  = `detailDetail`.
        layout = `ThreeColumnsMidExpanded`.
        hash_push( ).

      WHEN `END_CLOSE`.
        route  = `detail`.
        layout = `TwoColumnsMidExpanded`.
        hash_push( ).

      WHEN `STATE_CHANGED`.
        " onStateChanged: the layout is a two-way binding, so the model
        " already carries the value this event reports - but when a
        " NAVIGATION ARROW changed it, the original replace-navTo's the
        " URL: same route, new layout, no new history entry
        IF client->get_event_arg( ) = abap_true.
          layout = client->get_event_arg( 2 ).
          hash_push( abap_true ).
        ENDIF.

      WHEN `HASH_CHANGED`.
        " browser Back/Forward (or a manual edit) moved the app-owned hash -
        " the router's routeMatched: derive route, indices and layout from
        " the hash this request carries. The instance itself is untouched,
        " so search text and sort order survive like in the original
        hash_apply( client->get( )-s_config-hash ).
        end_page_show( ).

      WHEN `SEARCH`.
        " onSearch filters the table's items on Name
        query = to_upper( client->get_event_arg( ) ).
        IF query IS INITIAL.
          t_rows = t_products.
        ELSE.
          CLEAR temp15.
          t_rows = temp15.
          LOOP AT t_products INTO product.
            IF to_upper( product-name ) CS query.
              INSERT product INTO TABLE t_rows.
            ENDIF.
          ENDLOOP.
        ENDIF.
        rows_sort( ).

      WHEN `SORT`.
        " onSort flips the Name sorter; a thin frontend sorts the data it sends
        temp1 = boolc( descending = abap_false ).
        descending = temp1.
        rows_sort( ).

      WHEN `ADD`.
        " onAdd: MessageBox.show( 'This functionality is not ready yet.' )
        client->message_box_display( text  = `This functionality is not ready yet.`
                                     type  = `information`
                                     title = `Aw, Snap!` ).

    ENDCASE.

  ENDMETHOD.


  METHOD rows_sort.

    " the sorter on the items binding: Name ascending from the start, flipped
    " by onSort and kept across a search
    IF descending = abap_true.
      SORT t_rows BY name DESCENDING.
    ELSE.
      SORT t_rows BY name ASCENDING.
    ENDIF.

  ENDMETHOD.


  METHOD end_page_show.
        DATA temp16 TYPE string_table.
        DATA temp18 TYPE string_table.

    " the routes detailDetail and page2 both target the end column: the router
    " moves its NavContainer to the supplier page or to the about page
    CASE route.
      WHEN `page2`.
        CLEAR temp16.
        INSERT `fcl` INTO TABLE temp16.
        INSERT `to` INTO TABLE temp16.
        INSERT `aboutPage` INTO TABLE temp16.
        client->follow_up_action( val   = client->cs_event-control_by_id
                                  t_arg = temp16 ).
      WHEN `detailDetail`.
        CLEAR temp18.
        INSERT `fcl` INTO TABLE temp18.
        INSERT `to` INTO TABLE temp18.
        INSERT `supplierPage` INTO TABLE temp18.
        client->follow_up_action( val   = client->cs_event-control_by_id
                                  t_arg = temp18 ).
    ENDCASE.

  ENDMETHOD.


  METHOD hash_apply.

    " the router's routeMatched, read side: parse the app hash back into
    " route, indices and layout. The original's patterns: '' (the list
    " route without a layout, which Component.js opens on ONE column),
    " '{layout}' (the ':layout:' list route),
    " 'page2', 'detail/{product}/{layout}',
    " 'detailDetail/{product}/{supplier}/{layout}' - product/supplier are
    " INDICES into the mock collections, defaulting to 0 like the original's
    " `arguments.product || this._product || "0"`
    DATA path LIKE hash.
    DATA t_seg TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    DATA temp20 TYPE string.
    DATA temp21 TYPE string.
    DATA seg2 LIKE temp20.
    DATA temp22 TYPE string.
    DATA temp23 TYPE string.
    DATA seg3 LIKE temp22.
    DATA temp24 TYPE string.
    DATA temp25 TYPE string.
        DATA temp26 TYPE i.
        DATA temp27 TYPE string.
          FIELD-SYMBOLS <temp28> LIKE LINE OF t_products.
          DATA temp29 LIKE sy-tabix.
        DATA temp30 TYPE i.
        DATA temp31 TYPE i.
        DATA temp32 TYPE string.
        DATA temp33 TYPE string.
        DATA temp1 TYPE string.
          FIELD-SYMBOLS <temp1> LIKE LINE OF t_seg.
          DATA temp2 LIKE sy-tabix.
          FIELD-SYMBOLS <temp34> LIKE LINE OF t_products.
          DATA temp35 LIKE sy-tabix.
          FIELD-SYMBOLS <temp36> LIKE LINE OF t_suppliers.
          DATA temp37 LIKE sy-tabix.
        FIELD-SYMBOLS <temp38> LIKE LINE OF t_seg.
        DATA temp39 LIKE sy-tabix.
    path = hash.
    IF path CS `#`.
      path = substring_after( val = path sub = `#` ).
    ENDIF.
    path = shift_left( val = path sub = `/` ).
    SPLIT path AT `/` INTO TABLE t_seg.
    DELETE t_seg WHERE table_line IS INITIAL.

    CLEAR temp20.
    READ TABLE t_seg INTO temp21 INDEX 2.
    IF sy-subrc = 0.
      temp20 = temp21.
    ENDIF.
    seg2 = temp20.
    CLEAR temp22.
    READ TABLE t_seg INTO temp23 INDEX 3.
    IF sy-subrc = 0.
      temp22 = temp23.
    ENDIF.
    seg3 = temp22.

    CLEAR temp24.
    READ TABLE t_seg INTO temp25 INDEX 1.
    IF sy-subrc = 0.
      temp24 = temp25.
    ENDIF.
    CASE temp24.
      WHEN ``.
        route  = `list`.
        layout = `OneColumn`.

      WHEN `page2`.
        route  = `page2`.
        layout = `EndColumnFullScreen`.

      WHEN `detail`.
        route      = `detail`.
        IF seg2 CO `0123456789` AND seg2 IS NOT INITIAL AND strlen( seg2 ) <= 4.
          temp26 = seg2.
        ELSE.
          CLEAR temp26.
        ENDIF.
        product_ix = temp26.
        IF seg3 IS NOT INITIAL.
          temp27 = seg3.
        ELSE.
          temp27 = `TwoColumnsMidExpanded`.
        ENDIF.
        layout     = temp27.
        IF product_ix < lines( t_products ).
          temp29 = sy-tabix.
          READ TABLE t_products INDEX product_ix + 1 ASSIGNING <temp28>.
          sy-tabix = temp29.
          IF sy-subrc <> 0.
            ASSERT 1 = 0.
          ENDIF.
          detail_bind( <temp28>-productid ).
        ENDIF.

      WHEN `detailDetail`.
        route       = `detailDetail`.
        IF seg2 CO `0123456789` AND seg2 IS NOT INITIAL AND strlen( seg2 ) <= 4.
          temp30 = seg2.
        ELSE.
          CLEAR temp30.
        ENDIF.
        product_ix  = temp30.
        IF seg3 CO `0123456789` AND seg3 IS NOT INITIAL AND strlen( seg3 ) <= 4.
          temp31 = seg3.
        ELSE.
          CLEAR temp31.
        ENDIF.
        supplier_ix = temp31.
        CLEAR temp32.
        READ TABLE t_seg INTO temp33 INDEX 4.
        IF sy-subrc = 0.
          temp32 = temp33.
        ENDIF.
        IF temp32 IS NOT INITIAL.
          temp2 = sy-tabix.
          READ TABLE t_seg INDEX 4 ASSIGNING <temp1>.
          sy-tabix = temp2.
          IF sy-subrc <> 0.
            ASSERT 1 = 0.
          ENDIF.
          temp1 = <temp1>.
        ELSE.
          temp1 = `ThreeColumnsMidExpanded`.
        ENDIF.
        layout      = temp1.
        IF product_ix < lines( t_products ).
          temp35 = sy-tabix.
          READ TABLE t_products INDEX product_ix + 1 ASSIGNING <temp34>.
          sy-tabix = temp35.
          IF sy-subrc <> 0.
            ASSERT 1 = 0.
          ENDIF.
          detail_bind( <temp34>-productid ).
        ENDIF.
        IF supplier_ix < lines( t_suppliers ).
          temp37 = sy-tabix.
          READ TABLE t_suppliers INDEX supplier_ix + 1 ASSIGNING <temp36>.
          sy-tabix = temp37.
          IF sy-subrc <> 0.
            ASSERT 1 = 0.
          ENDIF.
          dd_text = <temp36>-text.
        ENDIF.

      WHEN OTHERS.
        " the single-segment ':layout:' list route, e.g. '#/OneColumn'
        route  = `list`.
        temp39 = sy-tabix.
        READ TABLE t_seg INDEX 1 ASSIGNING <temp38>.
        sy-tabix = temp39.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        layout = <temp38>.
    ENDCASE.

  ENDMETHOD.


  METHOD hash_push.

    DATA hash TYPE string.
    " the router's navTo, write side: compose the current route the way the
    " manifest patterns spell it and push it as the app-owned hash
    CASE route.
      WHEN `detail`.
        hash = |/detail/{ product_ix }/{ layout }|.
      WHEN `detailDetail`.
        hash = |/detailDetail/{ product_ix }/{ supplier_ix }/{ layout }|.
      WHEN `page2`.
        hash = `/page2`.
      WHEN OTHERS.
        hash = |/{ layout }|.
    ENDCASE.

    " a NAVIGATION ARROW rewrites the URL in place (the original's
    " replace-navTo) - everything else is a real, pushed history entry
    IF check_replace = abap_true.
      client->hash_replace( hash ).
    ELSE.
      client->hash_set( hash ).
    ENDIF.

  ENDMETHOD.


  METHOD model_init.

    " the full mock /ProductCollection, in the mock order - the items binding
    " carries NO sorter, so the backend owns the order. Do not add one: a
    " declared sorter is re-applied by JSONListBinding.update on every model
    " change (ClientListBinding.applySort), so it becomes the primary key and
    " the ABAP order survives only as a tiebreak - which is exactly what made
    " the Sort button unable to sort here
    DATA temp40 TYPE /z2ui5/cl_smpc_app_580=>ty_t_product.
    DATA temp41 LIKE LINE OF temp40.
    DATA temp42 TYPE /z2ui5/cl_smpc_app_580=>ty_t_product.
    DATA temp43 LIKE LINE OF temp42.
    DATA temp44 TYPE /z2ui5/cl_smpc_app_580=>ty_t_product.
    DATA temp45 LIKE LINE OF temp44.
    DATA temp46 TYPE /z2ui5/cl_smpc_app_580=>ty_t_supplier.
    DATA temp47 LIKE LINE OF temp46.
    CLEAR temp40.
    temp41-productid = `HT-1000`.
    temp41-name = `Notebook Basic 15`.
    temp41-maincategory = `Computer Systems`.
    temp41-category = `Laptops`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1000.jpg`.
    temp41-description = `Notebook Basic 15 with 2,80 GHz quad core, 15" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp41-price = `956`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1001`.
    temp41-name = `Notebook Basic 17`.
    temp41-maincategory = `Computer Systems`.
    temp41-category = `Laptops`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1001.jpg`.
    temp41-description = `Notebook Basic 17 with 2,80 GHz quad core, 17" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp41-price = `1249`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1002`.
    temp41-name = `Notebook Basic 18`.
    temp41-maincategory = `Computer Systems`.
    temp41-category = `Laptops`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1002.jpg`.
    temp41-description = `Notebook Basic 18 with 2,80 GHz quad core, 18" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp41-price = `1570`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1003`.
    temp41-name = `Notebook Basic 19`.
    temp41-maincategory = `Computer Systems`.
    temp41-category = `Laptops`.
    temp41-suppliername = `Smartcards`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1003.jpg`.
    temp41-description = `Notebook Basic 19 with 2,80 GHz quad core, 19" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp41-price = `1650`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1007`.
    temp41-name = `ITelO Vault`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1007.jpg`.
    temp41-description = `Digital Organizer with State-of-the-Art Storage Encryption`.
    temp41-price = `299`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1010`.
    temp41-name = `Notebook Professional 15`.
    temp41-maincategory = `Computer Systems`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1010.jpg`.
    temp41-description = `Notebook Professional 15 with 2,80 GHz quad core, 15" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp41-price = `1999`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1011`.
    temp41-name = `Notebook Professional 17`.
    temp41-maincategory = `Computer Systems`.
    temp41-category = `Laptops`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1011.jpg`.
    temp41-description = `Notebook Professional 17 with 2,80 GHz quad core, 17" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp41-price = `2299`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1020`.
    temp41-name = `ITelO Vault Net`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1020.jpg`.
    temp41-description = `Digital Organizer with State-of-the-Art Encryption for Storage and Network Communications`.
    temp41-price = `459`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1021`.
    temp41-name = `ITelO Vault SAT`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1021.jpg`.
    temp41-description = `Digital Organizer with State-of-the-Art Encryption for Storage and Secure Stellite Link`.
    temp41-price = `149`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1022`.
    temp41-name = `Comfort Easy`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1022.jpg`.
    temp41-description = `32 GB Digital Assistant with high-resolution color screen`.
    temp41-price = `1679`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1023`.
    temp41-name = `Comfort Senior`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1023.jpg`.
    temp41-description = `64 GB Digital Assistant with high-resolution color screen and synthesized voice output`.
    temp41-price = `512`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1030`.
    temp41-name = `Ergo Screen E-I`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Flat Screen Monitors`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1030.jpg`.
    temp41-description = `Optimum Hi-Resolution max. 1920 x 1080 @ 85Hz, Dot Pitch: 0.27mm`.
    temp41-price = `230`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1031`.
    temp41-name = `Ergo Screen E-II`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Flat Screen Monitors`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1031.jpg`.
    temp41-description = `Optimum Hi-Resolution max. 1920 x 1200 @ 85Hz, Dot Pitch: 0.26mm`.
    temp41-price = `285`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1032`.
    temp41-name = `Ergo Screen E-III`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Flat Screen Monitors`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1032.jpg`.
    temp41-description = `Optimum Hi-Resolution max. 2560 x 1440 @ 85Hz, Dot Pitch: 0.25mm`.
    temp41-price = `345`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1035`.
    temp41-name = `Flat Basic`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Flat Screen Monitors`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1035.jpg`.
    temp41-description = `Optimum Hi-Resolution max. 1600 x 1200 @ 85Hz, Dot Pitch: 0.24mm`.
    temp41-price = `399`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1036`.
    temp41-name = `Flat Future`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Flat Screen Monitors`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1036.jpg`.
    temp41-description = `Optimum Hi-Resolution max. 2048 x 1080 @ 85Hz, Dot Pitch: 0.26mm`.
    temp41-price = `430`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1037`.
    temp41-name = `Flat XL`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Flat Screen Monitors`.
    temp41-suppliername = `Very Best Screens`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1037.jpg`.
    temp41-description = `Optimum Hi-Resolution max. 2016 x 1512 @ 85Hz, Dot Pitch: 0.24mm`.
    temp41-price = `1230`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1040`.
    temp41-name = `Laser Professional Eco`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Printers`.
    temp41-suppliername = `Alpha Printers`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1040.jpg`.
    temp41-description = `Print 2400 dpi image quality color documents at speeds of up to 32 ppm (color) or 36 ppm (monochrome), letter/A4. Powerful 500 MHz processor, 512MB of memory`.
    temp41-price = `830`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1041`.
    temp41-name = `Laser Basic`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Printers`.
    temp41-suppliername = `Alpha Printers`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1041.jpg`.
    temp41-description = `Up to 22 ppm color or 24 ppm monochrome A4/letter, powerful 500 MHz processor and 128MB of memory`.
    temp41-price = `490`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1042`.
    temp41-name = `Laser Allround`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Printers`.
    temp41-suppliername = `Alpha Printers`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1042.jpg`.
    temp41-description = `Print up to 25 ppm letter and 24 ppm A4 color or monochrome, with Available first-page-out-time of less than 13 seconds for monochrome and less than 15 seconds for color`.
    temp41-price = `349`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1050`.
    temp41-name = `Ultra Jet Super Color`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Printers`.
    temp41-suppliername = `Alpha Printers`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1050.jpg`.
    temp41-description = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB, Ethernet`.
    temp41-price = `139`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1051`.
    temp41-name = `Ultra Jet Mobile`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Printers`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1051.jpg`.
    temp41-description = `1000 dpi x 1000 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB - excellent dimensions for the small office`.
    temp41-price = `99`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1052`.
    temp41-name = `Ultra Jet Super Highspeed`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Printers`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1052.jpg`.
    temp41-description = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB2.0, Ethernet`.
    temp41-price = `170`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1055`.
    temp41-name = `Multi Print`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Multifunction Printers`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1055.jpg`.
    temp41-description = `1000 dpi x 1000 dpi - up to 16 ppm (mono) / up to 15 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 1200dpi x 2400dpi)`.
    temp41-price = `99`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1056`.
    temp41-name = `Multi Color`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Multifunction Printers`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1056.jpg`.
    temp41-description = `1200 dpi x 1200 dpi - up to 25 ppm (mono) / up to 24 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 2400dpi x 4800dpi, high resolution)`.
    temp41-price = `119`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1060`.
    temp41-name = `Cordless Mouse`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Mice`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1060.jpg`.
    temp41-description = `Cordless Optical USB Mice, Laptop, Color: Black, Plug&Play`.
    temp41-price = `9`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1061`.
    temp41-name = `Speed Mouse`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Mice`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1061.jpg`.
    temp41-description = `Optical USB, PS/2 Mouse, Color: Blue, 3-button-functionality (incl. Scroll wheel)`.
    temp41-price = `7`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1062`.
    temp41-name = `Track Mouse`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Mice`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1062.jpg`.
    temp41-description = `Optical USB Mouse, Color: Red, 5-button-functionality(incl. Scroll wheel), Plug&Play`.
    temp41-price = `11`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1063`.
    temp41-name = `Ergonomic Keyboard`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Keyboards`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1063.jpg`.
    temp41-description = `Ergonomic USB Keyboard for Desktop, Plug&Play`.
    temp41-price = `14`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1064`.
    temp41-name = `Internet Keyboard`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Keyboards`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1064.jpg`.
    temp41-description = `Corded Keyboard with special keys for Internet Usability, USB`.
    temp41-price = `16`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1065`.
    temp41-name = `Media Keyboard`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Keyboards`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1065.jpg`.
    temp41-description = `Corded Ergonomic Keyboard with special keys for Media Usability, USB`.
    temp41-price = `26`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1066`.
    temp41-name = `Mousepad`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Mousepads`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1066.jpg`.
    temp41-description = `Nice mouse pad with ITelO Logo`.
    temp41-price = `6.99`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1067`.
    temp41-name = `Ergo Mousepad`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Mousepads`.
    temp41-suppliername = `Oxynum`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1067.jpg`.
    temp41-description = `Ergonomic mouse pad with ITelO Logo`.
    temp41-price = `8.99`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1068`.
    temp41-name = `Designer Mousepad`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Mousepads`.
    temp41-suppliername = `Fasttech`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1068.jpg`.
    temp41-description = `ITelO Mousepad Special Edition`.
    temp41-price = `12.99`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1069`.
    temp41-name = `Universal card reader`.
    temp41-maincategory = `Computer Systems`.
    temp41-category = `Computer System Accessories`.
    temp41-suppliername = `Fasttech`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1069.jpg`.
    temp41-description = `Universal card reader`.
    temp41-price = `14`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1070`.
    temp41-name = `Proctra X`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Graphic Cards`.
    temp41-suppliername = `Ultrasonic United`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1070.jpg`.
    temp41-description = `Proctra X: PCI-E GDDR5 3072MB`.
    temp41-price = `70.9`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1071`.
    temp41-name = `Gladiator MX`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Graphic Cards`.
    temp41-suppliername = `Ultrasonic United`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1071.jpg`.
    temp41-description = `Gladiator XLN: PCI-E GDDR5 3072MB DVI Out, TV Out low-noise`.
    temp41-price = `81.7`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1072`.
    temp41-name = `Hurricane GX`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Graphic Cards`.
    temp41-suppliername = `Ultrasonic United`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1072.jpg`.
    temp41-description = `Hurricane GX: PCI-E 691 GFLOPS game-optimized`.
    temp41-price = `101.2`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1073`.
    temp41-name = `Hurricane GX/LN`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Graphic Cards`.
    temp41-suppliername = `Smartcards`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1073.jpg`.
    temp41-description = `Hurricane GX/LN: PCI-E 691 GFLOPS game-optimized, low-noise.`.
    temp41-price = `139.99`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1080`.
    temp41-name = `Photo Scan`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Scanners`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1080.jpg`.
    temp41-description = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - Hi-Speed USB - Bluetooth`.
    temp41-price = `129`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1081`.
    temp41-name = `Power Scan`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Scanners`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1081.jpg`.
    temp41-description = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - SCSI for backward compatibility`.
    temp41-price = `89`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1082`.
    temp41-name = `Jet Scan Professional`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Scanners`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1082.jpg`.
    temp41-description = `Flatbed scanner - Letter - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp41-price = `169`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1083`.
    temp41-name = `Jet Scan Professional`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Scanners`.
    temp41-suppliername = `Printer for All`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1083.jpg`.
    temp41-description = `Flatbed scanner - A4 - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp41-price = `189`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1085`.
    temp41-name = `Copymaster`.
    temp41-maincategory = `Printers & Scanners`.
    temp41-category = `Multifunction Printers`.
    temp41-suppliername = `Alpha Printers`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1085.jpg`.
    temp41-description = `Copymaster`.
    temp41-price = `1499`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1090`.
    temp41-name = `Surround Sound`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Speakers`.
    temp41-suppliername = `Speaker Experts`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1090.jpg`.
    temp41-description = `PC multimedia speakers - 5 Watt (Total)`.
    temp41-price = `39`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1091`.
    temp41-name = `Blaster Extreme`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Speakers`.
    temp41-suppliername = `Speaker Experts`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1091.jpg`.
    temp41-description = `PC multimedia speakers - 10 Watt (Total) - 2-way`.
    temp41-price = `26`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1092`.
    temp41-name = `Sound Booster`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Speakers`.
    temp41-suppliername = `Speaker Experts`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1092.jpg`.
    temp41-description = `PC multimedia speakers - optimized for Blutooth/A2DP`.
    temp41-price = `45`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1095`.
    temp41-name = `Lovely Sound 5.1 Wireless`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Fasttech`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1095.jpg`.
    temp41-description = `5.1 Headset, 40 Hz-20 kHz, Wireless`.
    temp41-price = `49`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1096`.
    temp41-name = `Lovely Sound 5.1`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Fasttech`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1096.jpg`.
    temp41-description = `5.1 Headset, 40 Hz-20 kHz, 3m cable`.
    temp41-price = `39`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1097`.
    temp41-name = `Lovely Sound Stereo`.
    temp41-maincategory = `Computer Components`.
    temp41-category = `Accessories`.
    temp41-suppliername = `Fasttech`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1097.jpg`.
    temp41-description = `5.1 Headset, 40 Hz-20 kHz, 1m cable`.
    temp41-price = `29`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1100`.
    temp41-name = `Smart Office`.
    temp41-maincategory = `Software`.
    temp41-category = `Software`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1100.jpg`.
    temp41-description = `Complete package, 1 User, Office Applications (word processing, spreadsheet, presentations)`.
    temp41-price = `89.9`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1101`.
    temp41-name = `Smart Design`.
    temp41-maincategory = `Software`.
    temp41-category = `Software`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1101.jpg`.
    temp41-description = `Complete package, 1 User, Image editing, processing`.
    temp41-price = `79.9`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    temp41-productid = `HT-1102`.
    temp41-name = `Smart Network`.
    temp41-maincategory = `Software`.
    temp41-category = `Software`.
    temp41-suppliername = `Technocom`.
    temp41-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1102.jpg`.
    temp41-description = `Complete package, 1 User, Network Software Utilities, Useful Applications and Documentation`.
    temp41-price = `69`.
    temp41-currencycode = `EUR`.
    INSERT temp41 INTO TABLE temp40.
    t_products = temp40.
    CLEAR temp42.
    temp42 = t_products.
    temp43-productid = `HT-1103`.
    temp43-name = `Smart Multimedia`.
    temp43-maincategory = `Software`.
    temp43-category = `Software`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1103.jpg`.
    temp43-description = `Complete package, 1 User, different Multimedia applications, playing music, watching DVDs, only with this Smart package`.
    temp43-price = `77`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1104`.
    temp43-name = `Smart Games`.
    temp43-maincategory = `Software`.
    temp43-category = `Software`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1104.jpg`.
    temp43-description = `Complete package, 1 User, various games for amusement, logic, action, jump&run`.
    temp43-price = `55`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1105`.
    temp43-name = `Smart Internet Antivirus`.
    temp43-maincategory = `Software`.
    temp43-category = `Software`.
    temp43-suppliername = `Brainsoft`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1105.jpg`.
    temp43-description = `Complete package, 1 User, highly recommended for internet users as anti-virus protection`.
    temp43-price = `29`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1106`.
    temp43-name = `Smart Firewall`.
    temp43-maincategory = `Software`.
    temp43-category = `Software`.
    temp43-suppliername = `Brainsoft`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1106.jpg`.
    temp43-description = `Complete package, 1 User, recommended for internet users, protect your PC against cyber-crime`.
    temp43-price = `34`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1107`.
    temp43-name = `Smart Money`.
    temp43-maincategory = `Software`.
    temp43-category = `Software`.
    temp43-suppliername = `Brainsoft`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1107.jpg`.
    temp43-description = `Complete package, 1 User, bring your money in your mind, see what you have and what you want`.
    temp43-price = `29.9`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1110`.
    temp43-name = `PC Lock`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Computer System Accessories`.
    temp43-suppliername = `Red Point Stores`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1110.jpg`.
    temp43-description = `Robust 3m anti-burglary protection for your laptop computer`.
    temp43-price = `8.9`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1111`.
    temp43-name = `Notebook Lock`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Computer System Accessories`.
    temp43-suppliername = `Red Point Stores`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1111.jpg`.
    temp43-description = `Robust 1m anti-burglary protection for your desktop computer`.
    temp43-price = `6.9`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1112`.
    temp43-name = `Web cam reality`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Computer System Accessories`.
    temp43-suppliername = `Red Point Stores`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1112.jpg`.
    temp43-description = `Color webcam, color, High-Speed USB`.
    temp43-price = `39`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1113`.
    temp43-name = `Screen clean`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Computer System Accessories`.
    temp43-suppliername = `Red Point Stores`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1113.jpg`.
    temp43-description = `10 separately packed screen wipes`.
    temp43-price = `2.3`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1114`.
    temp43-name = `Fabric bag professional`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Computer System Accessories`.
    temp43-suppliername = `Red Point Stores`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1114.jpg`.
    temp43-description = `Notebook bag, plenty of room for stationery and writing materials`.
    temp43-price = `31`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1115`.
    temp43-name = `Wireless DSL Router`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Telecommunications`.
    temp43-suppliername = `Red Point Stores`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1115.jpg`.
    temp43-description = `Wireless DSL Router (available in blue, black and silver)`.
    temp43-price = `49`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1116`.
    temp43-name = `Wireless DSL Router / Repeater`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Telecommunications`.
    temp43-suppliername = `Red Point Stores`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1116.jpg`.
    temp43-description = `Wireless DSL Router / Repeater (available in blue, black and silver)`.
    temp43-price = `59`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1117`.
    temp43-name = `Wireless DSL Router / Repeater and Print Server`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Telecommunications`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1117.jpg`.
    temp43-description = `Wireless DSL Router / Repeater and Print Server (available in blue, black and silver)`.
    temp43-price = `69`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1118`.
    temp43-name = `USB Stick`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Computer System Accessories`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1118.jpg`.
    temp43-description = `USB 2.0 High-Speed 64 GB`.
    temp43-price = `35`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1119`.
    temp43-name = `Travel Adapter`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1119.jpg`.
    temp43-description = `Universal Travel Adapter`.
    temp43-price = `79`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1120`.
    temp43-name = `Cordless Bluetooth Keyboard, english international`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Keyboards`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1120.jpg`.
    temp43-description = `Cordless Bluetooth Keyboard with English keys`.
    temp43-price = `29`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1137`.
    temp43-name = `Flat XXL`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Flat Screen Monitors`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1137.jpg`.
    temp43-description = `Optimum Hi-Resolution max. 2048 × 1536 @ 85Hz, Dot Pitch: 0.24mm`.
    temp43-price = `1430`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1138`.
    temp43-name = `Pocket Mouse`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Mice`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1138.jpg`.
    temp43-description = `Portable pocket Mouse with retracting cord`.
    temp43-price = `23`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1210`.
    temp43-name = `PC Power Station`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `PCs`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1210.jpg`.
    temp43-description = `PC Power Station with 3,4 Ghz quad-core, 32 GB DDR3 SDRAM, feels like Available PC, Windows 8 Pro`.
    temp43-price = `2399`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1251`.
    temp43-name = `Astro Laptop 1516`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Laptops`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1251.jpg`.
    temp43-description = `Flexible Laptop with 2,5 GHz Quad Core, 15" HD TN, 16 GB DDR SDRAM, 256 GB SSD, Windows 10 Pro`.
    temp43-price = `989`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1252`.
    temp43-name = `Astro Phone 6`.
    temp43-maincategory = `Smartphones & Tablets`.
    temp43-category = `Smartphones and Tablets`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1252.jpg`.
    temp43-description = `6 inch 1280x800 HD display (216 ppi), Quad-core processor, 8 GB internal storage (actual formatted capacity will be less), 3050 mAh battery (Up to 8 hours of active use), grey or black`.
    temp43-price = `649`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1253`.
    temp43-name = `Benda Laptop 1408`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Laptops`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1253.jpg`.
    temp43-description = `Flexible Laptop with 2,5 GHz Dual Core, 14" HD+ TN, 8 GB DDR SDRAM, 324 GB SSD, Windows 10 Pro`.
    temp43-price = `976`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1254`.
    temp43-name = `Bending Screen 21HD`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Flat Screens`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1254.jpg`.
    temp43-description = `Optimum Hi-Resolution Widescreen max. 1920 x 1080 @ 85Hz, Dot Pitch: 0.27mm, HDMI, Discontinued-Sub`.
    temp43-price = `250`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1255`.
    temp43-name = `Broad Screen 22HD`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Flat Screens`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1255.jpg`.
    temp43-description = `Optimum Hi-Resolution Widescreen max. 2048 x 1080 @ 85Hz, Dot Pitch: 0.27mm, HDMI, Discontinued-Sub`.
    temp43-price = `270`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1256`.
    temp43-name = `Cerdik Phone 7`.
    temp43-maincategory = `Smartphones & Tablets`.
    temp43-category = `Smartphones and Tablets`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1256.jpg`.
    temp43-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage (actual formatted capacity will be less), 4325 mAh battery (Up to 8 hours of active use), white or black`.
    temp43-price = `549`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1257`.
    temp43-name = `Cepat Tablet 10.5`.
    temp43-maincategory = `Smartphones & Tablets`.
    temp43-category = `Smartphones and Tablets`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1257.jpg`.
    temp43-description = `10.5-inch Multitouch HD Screen (1280 x 800), 16GB Internal Memory, Wireless N Wi-Fi; Bluetooth, GPS Enabled, 1GHz Dual-Core Processor`.
    temp43-price = `549`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1258`.
    temp43-name = `Cepat Tablet 8`.
    temp43-maincategory = `Smartphones & Tablets`.
    temp43-category = `Smartphones and Tablets`.
    temp43-suppliername = `Ultrasonic United`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1258.jpg`.
    temp43-description = `8-inch Multitouch HD Screen (2000 x 1500) 32GB Internal Memory, Wireless N Wi-Fi, Bluetooth, GPS Enabled, 1.5 GHz Quad-Core Processor`.
    temp43-price = `529`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1500`.
    temp43-name = `Server Basic`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Servers`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1500.jpg`.
    temp43-description = `Dual socket, quad-core processing server with 1333 MHz Front Side Bus with 10Gb connectivity`.
    temp43-price = `5000`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1501`.
    temp43-name = `Server Professional`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Servers`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1501.jpg`.
    temp43-description = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 10Gb connectivity`.
    temp43-price = `15000`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1502`.
    temp43-name = `Server Power Pro`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Servers`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1502.jpg`.
    temp43-description = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 100Gb connectivity`.
    temp43-price = `25000`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1600`.
    temp43-name = `Family PC Basic`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Desktop Computers`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1600.jpg`.
    temp43-description = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Graphic Card: Proctra X, Windows 8`.
    temp43-price = `600`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1601`.
    temp43-name = `Family PC Pro`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Desktop Computers`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1601.jpg`.
    temp43-description = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp43-price = `900`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1602`.
    temp43-name = `Gaming Monster`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Desktop Computers`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1602.jpg`.
    temp43-description = `3,4 Ghz quad core, 8 GB DDR3 SDRAM, 2000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp43-price = `1200`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-1603`.
    temp43-name = `Gaming Monster Pro`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Desktop Computers`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-1603.jpg`.
    temp43-description = `3,4 Ghz quad core, 16 GB DDR3 SDRAM, 4000 GB Hard Disc, Graphic Card: Hurricane GX, Windows 8`.
    temp43-price = `1700`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-2000`.
    temp43-name = `7" Widescreen Portable DVD Player w MP3`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2000.jpg`.
    temp43-description = `7" LCD Screen, storage battery holds up to 6 hours!`.
    temp43-price = `249.99`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-2001`.
    temp43-name = `10" Portable DVD player`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2001.jpg`.
    temp43-description = `10" LCD Screen, storage battery holds up to 8 hours`.
    temp43-price = `449.99`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-2002`.
    temp43-name = `Portable DVD Player with 9" LCD Monitor`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2002.jpg`.
    temp43-description = `9" LCD Screen, storage holds up to 8 hours, 2 speakers included`.
    temp43-price = `853.99`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-2025`.
    temp43-name = `CD/DVD case: 264 sleeves`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2025.jpg`.
    temp43-description = `Organizer and protective case for 264 CDs and DVDs`.
    temp43-price = `44.99`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-2026`.
    temp43-name = `Audio/Video Cable Kit - 4m`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2026.jpg`.
    temp43-description = `Quality cables for notebooks and projectors`.
    temp43-price = `29.99`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-2027`.
    temp43-name = `Removable CD/DVD Laser Labels`.
    temp43-maincategory = `Computer Systems`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-2027.jpg`.
    temp43-description = `Removable jewel case labels, zero residues (100)`.
    temp43-price = `8.99`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6100`.
    temp43-name = `Beam Breaker B-1`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Titanium`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6100.jpg`.
    temp43-description = `720p, DLP Projector max. 8,45 Meter, 2D`.
    temp43-price = `469`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6101`.
    temp43-name = `Beam Breaker B-2`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6101.jpg`.
    temp43-description = `1080p, DLP max.9,34 Meter, 2D-ready`.
    temp43-price = `679`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6102`.
    temp43-name = `Beam Breaker B-3`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Technocom`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6102.jpg`.
    temp43-description = `1080p, DLP max. 12,3 Meter, 3D-ready`.
    temp43-price = `889`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6110`.
    temp43-name = `Play Movie`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Fasttech`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6110.jpg`.
    temp43-description = `CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp43-price = `130`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6111`.
    temp43-name = `Record Movie`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Fasttech`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6111.jpg`.
    temp43-description = `160 GB HDD, CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp43-price = `288`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6120`.
    temp43-name = `ITelo MusicStick`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Fasttech`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6120.jpg`.
    temp43-description = `64 GB USB Music-on-Available-Stick`.
    temp43-price = `45`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6121`.
    temp43-name = `ITelo Jog-Mate`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Fasttech`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6121.jpg`.
    temp43-description = `ITelo Jog-Mate 64 GB HDD and Color Display, can play movies`.
    temp43-price = `63`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6122`.
    temp43-name = `Power Pro Player 40`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Fasttech`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6122.jpg`.
    temp43-description = `MP3-Player with 40 GB HDD and Color Display, can play movies`.
    temp43-price = `167`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6123`.
    temp43-name = `Power Pro Player 80`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Fasttech`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6123.jpg`.
    temp43-description = `MP3-Player with 80 GB SSD and Color Display, can play movies`.
    temp43-price = `299`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6130`.
    temp43-name = `Flat Watch HD32`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Flat Screen TVs`.
    temp43-suppliername = `Very Best Screens`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6130.jpg`.
    temp43-description = `32-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp43-price = `1459`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6131`.
    temp43-name = `Flat Watch HD37`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Flat Screen TVs`.
    temp43-suppliername = `Very Best Screens`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6131.jpg`.
    temp43-description = `37-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp43-price = `1199`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-6132`.
    temp43-name = `Flat Watch HD41`.
    temp43-maincategory = `TV, Video & HiFi`.
    temp43-category = `Flat Screen TVs`.
    temp43-suppliername = `Very Best Screens`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-6132.jpg`.
    temp43-description = `41-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp43-price = `899`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    temp43-productid = `HT-7000`.
    temp43-name = `Copperberry`.
    temp43-maincategory = `Computer Components`.
    temp43-category = `Accessories`.
    temp43-suppliername = `Fasttech`.
    temp43-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7000.jpg`.
    temp43-description = `Our new multifunctional Handheld with phone function in copper`.
    temp43-price = `549`.
    temp43-currencycode = `EUR`.
    INSERT temp43 INTO TABLE temp42.
    t_products = temp42.
    CLEAR temp44.
    temp44 = t_products.
    temp45-productid = `HT-7010`.
    temp45-name = `Silverberry`.
    temp45-maincategory = `Computer Components`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Fasttech`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7010.jpg`.
    temp45-description = `Our new multifunctional Handheld with phone function in silver`.
    temp45-price = `549`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-7020`.
    temp45-name = `Goldberry`.
    temp45-maincategory = `Computer Components`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Fasttech`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7020.jpg`.
    temp45-description = `Our new multifunctional Handheld with phone function in gold`.
    temp45-price = `549`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-7030`.
    temp45-name = `Platinberry`.
    temp45-maincategory = `Computer Components`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Fasttech`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-7030.jpg`.
    temp45-description = `Our new multifunctional Handheld with phone function in platinum`.
    temp45-price = `549`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-8000`.
    temp45-name = `ITelO FlexTop I4000`.
    temp45-maincategory = `Computer Systems`.
    temp45-category = `Laptops`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8000.jpg`.
    temp45-description = `Notebook with 2,80 GHz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp45-price = `799`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-8001`.
    temp45-name = `ITelO FlexTop I6300c`.
    temp45-maincategory = `Computer Systems`.
    temp45-category = `Laptops`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8001.jpg`.
    temp45-description = `Notebook with 2,80 GHz dual core, 8 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp45-price = `799`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-8002`.
    temp45-name = `ITelO FlexTop I9100`.
    temp45-maincategory = `Computer Systems`.
    temp45-category = `Laptops`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8002.jpg`.
    temp45-description = `Notebook with 2,80 GHz quad core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp45-price = `1199`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-8003`.
    temp45-name = `ITelO FlexTop I9800`.
    temp45-maincategory = `Computer Systems`.
    temp45-category = `Laptops`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-8003.jpg`.
    temp45-description = `Notebook with 2,80 GHz quad core, 8 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp45-price = `1388`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9991`.
    temp45-name = `Smartphone Leather Case`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Ultrasonic United`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9991.jpg`.
    temp45-description = `Button Clasp, Quality Material, 100% Leather, compatible with many smartphone models`.
    temp45-price = `25`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9992`.
    temp45-name = `Smartphone Alpha`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Smartphones and Tablets`.
    temp45-suppliername = `Ultrasonic United`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9992.jpg`.
    temp45-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage (actual formatted capacity will be less), 4325 mAh battery (Up to 8 hours of active use), white or black`.
    temp45-price = `599`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9993`.
    temp45-name = `Mini Tablet`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Smartphones and Tablets`.
    temp45-suppliername = `Ultrasonic United`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9993.jpg`.
    temp45-description = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage, 4325 mAh battery (Up to 8 hours of active use)`.
    temp45-price = `833`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9994`.
    temp45-name = `Camcorder View`.
    temp45-maincategory = `TV, Video & HiFi`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Ultrasonic United`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9994.jpg`.
    temp45-description = `1920x1080 Full HD, image stabilization reduces blur, 27x Optical / 32x Extended Zoom, wide angle Lens, 2.7" wide LCD display`.
    temp45-price = `1388`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9995`.
    temp45-name = `Tablet Pouch`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9995.jpg`.
    temp45-description = `Stylish tablet pouch, protects from scratches, color: black`.
    temp45-price = `20`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9996`.
    temp45-name = `Tablet Pouch`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9996.jpg`.
    temp45-description = `Stylish tablet pouch, protects from scratches, color: black`.
    temp45-price = `20`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9997`.
    temp45-name = `e-Book Reader ReadMe`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Smartphones and Tablets`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9997.jpg`.
    temp45-description = `6-Inch E Ink Screen, Access To e-book Store, Adjustable Font Styles and Sizes, Stores Up To 1,000 Books`.
    temp45-price = `33`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9998`.
    temp45-name = `Smartphone Beta`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Smartphones and Tablets`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9998.jpg`.
    temp45-description = `5 Megapixel Camera, Wi-Fi 802.11 b/g/n, Bluetooth, GPS Available-GPS support`.
    temp45-price = `30`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `HT-9999`.
    temp45-name = `Maxi Tablet`.
    temp45-maincategory = `Smartphones & Tablets`.
    temp45-category = `Tablets`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/HT-9999.jpg`.
    temp45-description = `10.1-inch Multitouch HD Screen (1280 x 800), 16GB Internal Memory, Wireless N Wi-Fi; Bluetooth, GPS Enabled, 1GHz Dual-Core Processor`.
    temp45-price = `749`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    temp45-productid = `PF-1000`.
    temp45-name = `Flyer`.
    temp45-maincategory = `Computer Systems`.
    temp45-category = `Accessories`.
    temp45-suppliername = `Titanium`.
    temp45-productpicurl = `https://sdk.openui5.org/test-resources/sap/ui/documentation/sdk/images/PF-1000.jpg`.
    temp45-description = `Flyer for our product palette`.
    temp45-price = `0`.
    temp45-currencycode = `EUR`.
    INSERT temp45 INTO TABLE temp44.
    t_products = temp44.

    " /ProductCollectionStats/Filters/1/values - the twelve suppliers
    CLEAR temp46.
    temp47-text = `Titanium`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Technocom`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Red Point Stores`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Very Best Screens`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Smartcards`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Alpha Printers`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Printer for All`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Oxynum`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Fasttech`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Ultrasonic United`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Speaker Experts`.
    INSERT temp47 INTO TABLE temp46.
    temp47-text = `Brainsoft`.
    INSERT temp47 INTO TABLE temp46.
    t_suppliers = temp46.

  ENDMETHOD.

ENDCLASS.
