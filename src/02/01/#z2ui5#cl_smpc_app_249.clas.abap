" @keywords button sap.m buttonwithbadge verticallayout toolbar title label flexbox badgecustomdata text stepinput input
" @summary Button with a Badge attached
" @origin sap.m.sample.ButtonWithBadge - https://sdk.openui5.org/entity/sap.m.Button/sample/sap.m.sample.ButtonWithBadge (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_249 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    " p LENGTH 8, not i: all three are two-way bound to a FREE-ENTRY control
    " (two Inputs of type Number, one StepInput), and the write-back is a bare
    " ABAP assignment inside ajson's value_to_abap - so whatever the user types
    " is converted with no CONV to guard. `<input type="number">` accepts any
    " valid floating-point literal, so eleven digits overflow i and the
    " round-trip dies with JSON_PARSING_ERROR - attribute 'BADGEMIN' before
    " on_event ever runs, which is what made the accepted-range check below
    " (1 <= min <= max <= 9999) unreachable for exactly the entries it exists
    " to reject. p keeps the JSON node numeric, which the model-serializes-real-
    " numbers rule this port rests on requires - the string-mirror idiom (app
    " 363) would break it. Same type and reason as apps 180 and 247
    DATA badgemin     TYPE p LENGTH 8 DECIMALS 0.
    DATA badgemax     TYPE p LENGTH 8 DECIMALS 0.
    DATA badgecurrent TYPE p LENGTH 8 DECIMALS 0.
    DATA buttontype   TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.
    " the controller's clamped min/max mirrors (iMinValue/iMaxValue) - the
    " last ACCEPTED values an invalid entry is reset to
    DATA min_accepted TYPE i.
    DATA max_accepted TYPE i.

    METHODS view_display.
    METHODS badge_min_apply.
    METHODS badge_max_apply.
    METHODS on_event.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_249 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:core` v = `sap.ui.core`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns:l`    v = `sap.ui.layout`
        )->a( n = `height`     v = `100%`

        )->ele( `Page`
            )->a( n = `title` v = `Button with Badge`

            )->ele( `content`
                )->ele( n = `VerticalLayout` ns = `l`
                    )->a( n = `class` v = `sapUiContentPadding`
                    )->a( n = `width` v = `100%`

                    )->ele( `Toolbar`
                        )->ele( `content`
                            )->tag( `Title`
                                )->a( n = `text` v = `Buttons`

                        )->end(
                    )->end(
                    )->tag( `Label`
                        )->a( n = `class` v = `sapUiTinyMarginBeginEnd sapUiTinyMarginTop`
                        )->a( n = `text`  v = `Default (Counter) BadgeStyle`

                    )->ele( `FlexBox`
                        )->a( n = `class` v = `sapUiTinyMarginBeginEnd sapUiTinyMarginTop`
                        )->a( n = `wrap`  v = `Wrap`

                        )->ele( `Button`
                            )->a( n = `id`         v = `DefaultIconButton`
                            )->a( n = `class`      v = `sapUiTinyMarginEnd`
                            )->a( n = `icon`       v = `sap-icon://cart`
                            )->a( n = `type`       v = client->_bind( buttontype )
                            )->a( n = `badgeStyle` v = `Default`

                            )->ele( `customData`
                                " onInit and currentChangeHandler overwrite the literal 5 of the two
                                " Default buttons with the StepInput's value - bound to the same field
                                )->tag( `BadgeCustomData`
                                    )->a( n = `key`     v = `badge`
                                    )->a( n = `value`   v = client->_bind( badgecurrent )
                                    )->a( n = `visible` v = `true`

                            )->end(
                        )->end(

                        )->ele( `Button`
                            )->a( n = `id`         v = `DefaultTextButton`
                            )->a( n = `class`      v = `sapUiTinyMarginEnd`
                            )->a( n = `text`       v = `Button with Badge`
                            )->a( n = `type`       v = client->_bind( buttontype )
                            )->a( n = `badgeStyle` v = `Default`

                            )->ele( `customData`
                                )->tag( `BadgeCustomData`
                                    )->a( n = `key`     v = `badge`
                                    )->a( n = `value`   v = client->_bind( badgecurrent )
                                    )->a( n = `visible` v = `true`

                            )->end(
                        )->end(
                    )->end(
                    )->tag( `Label`
                        )->a( n = `class` v = `sapUiTinyMarginBeginEnd sapUiTinyMarginTop`
                        )->a( n = `text`  v = `Attention BadgeStyle`

                    )->ele( `FlexBox`
                        )->a( n = `class` v = `sapUiTinyMarginBeginEnd sapUiTinyMarginTop`
                        )->a( n = `wrap`  v = `Wrap`

                        )->ele( `Button`
                            )->a( n = `id`         v = `AttentionIconButton`
                            )->a( n = `class`      v = `sapUiTinyMarginEnd`
                            )->a( n = `icon`       v = `sap-icon://cart`
                            )->a( n = `type`       v = client->_bind( buttontype )
                            )->a( n = `badgeStyle` v = `Attention`

                            )->ele( `customData`
                                )->tag( `BadgeCustomData`
                                    )->a( n = `key`     v = `badge`
                                    )->a( n = `value`   v = `5`
                                    )->a( n = `visible` v = `true`

                            )->end(
                        )->end(

                        )->ele( `Button`
                            )->a( n = `id`         v = `AttentionTextButton`
                            )->a( n = `class`      v = `sapUiTinyMarginEnd`
                            )->a( n = `text`       v = `Button with Badge`
                            )->a( n = `type`       v = client->_bind( buttontype )
                            )->a( n = `badgeStyle` v = `Attention`

                            )->ele( `customData`
                                )->tag( `BadgeCustomData`
                                    )->a( n = `key`     v = `badge`
                                    )->a( n = `value`   v = `5`
                                    )->a( n = `visible` v = `true`

                            )->end(
                        )->end(
                    )->end(

                    )->ele( `Toolbar`
                        )->a( n = `class` v = `sapUiSmallMarginTop`
                        )->ele( `content`
                            )->tag( `Title`
                                )->a( n = `text` v = `Badge min, max and current values`

                        )->end(
                    )->end(

                    )->ele( `FlexBox`
                        )->a( n = `class`          v = `sapUiTinyMarginBeginEnd`
                        )->a( n = `alignItems`     v = `Center`
                        )->a( n = `justifyContent` v = `Start`
                        )->tag( `Text`
                            )->a( n = `renderWhitespace` v = `true`
                            )->a( n = `width`            v = `150px`
                            )->a( n = `text`             v = `Current badge value is `
                        )->tag( `StepInput`
                            )->a( n = `id`    v = `CurrentValue`
                            )->a( n = `value` v = client->_bind( badgecurrent )
                            )->a( n = `width` v = `130px`

                    )->end(

                    )->ele( `FlexBox`
                        )->a( n = `class`          v = `sapUiTinyMarginBeginEnd`
                        )->a( n = `alignItems`     v = `Center`
                        )->a( n = `justifyContent` v = `Start`
                        )->tag( `Text`
                            )->a( n = `renderWhitespace` v = `true`
                            )->a( n = `width`            v = `150px`
                            )->a( n = `text`             v = `Limit badge value from `
                        )->tag( `Input`
                            )->a( n = `id`     v = `MinInput`
                            )->a( n = `value`  v = client->_bind( badgemin )
                            )->a( n = `width`  v = `55px`
                            )->a( n = `type`   v = `Number`
                            )->a( n = `change` v = client->_event( `MIN_CHANGE` )
                        )->tag( `Text`
                            )->a( n = `renderWhitespace` v = `true`
                            )->a( n = `text`             v = ` to `
                        )->tag( `Input`
                            )->a( n = `id`     v = `MaxInput`
                            )->a( n = `value`  v = client->_bind( badgemax )
                            )->a( n = `width`  v = `55px`
                            )->a( n = `type`   v = `Number`
                            )->a( n = `change` v = client->_event( `MAX_CHANGE` )

                    )->end(
                    )->tag( `Text`
                        )->a( n = `class`            v = `sapUiTinyMarginBeginEnd`
                        )->a( n = `renderWhitespace` v = `true`
                        )->a( n = `text`             v = `(fill something in 'from' and/or 'to' fields to test)`

                    )->ele( `Toolbar`
                        )->a( n = `class` v = `sapUiSmallMarginTop`
                        )->ele( `content`
                            )->tag( `Title`
                                )->a( n = `text` v = `Button properties`

                        )->end(
                    )->end(
                    )->tag( `MessageStrip`
                        )->a( n = `class`               v = `sapUiSmallMarginTop sapUiTinyMarginBeginEnd`
                        )->a( n = `enableFormattedText` v = `true`
                        )->a( n = `text`                v = `Although badges can technically be displayed on the <strong>Accept</strong>, <strong>Reject</strong>, and <strong>Attention</strong> button variants, ` &&
                                                            `this is not recommended. These variants already communicate a specific action through their color, ` &&
                                                            `making it unclear whether a numeric badge refers to the action's outcome or an associated item count. ` &&
                                                            `Badges are intended only for the <strong>Default</strong> and <strong>Icon-only</strong> buttons ` &&
                                                            `to display notification counts or the number of related items (for example, unread messages or selected items).`
                        )->a( n = `type`                v = `Warning`
                        )->a( n = `showIcon`            v = `true`

                    )->ele( `FlexBox`
                        )->a( n = `class`          v = `sapUiTinyMarginBeginEnd`
                        )->a( n = `alignItems`     v = `Center`
                        )->a( n = `justifyContent` v = `Start`
                        )->tag( `Text`
                            )->a( n = `renderWhitespace` v = `true`
                            )->a( n = `width`            v = `39px`
                            )->a( n = `text`             v = `Type  `

                        )->ele( `Select`
                            )->a( n = `id`          v = `ButtonType`
                            )->a( n = `selectedKey` v = client->_bind( buttontype )
                            )->tag( n = `Item` ns = `core`
                                )->a( n = `key`  v = `Default`
                                )->a( n = `text` v = `Default`
                            )->tag( n = `Item` ns = `core`
                                )->a( n = `key`  v = `Transparent`
                                )->a( n = `text` v = `Transparent`
                            )->tag( n = `Item` ns = `core`
                                )->a( n = `key`  v = `Emphasized`
                                )->a( n = `text` v = `Emphasized`

                        )->end(
                    )->end(

                    )->ele( `Toolbar`
                        )->a( n = `class` v = `sapUiSmallMarginTop`
                        )->ele( `content`
                            )->tag( `Title`
                                )->a( n = `text` v = `Notes`

                        )->end(
                    )->end(
                    )->tag( `Text`
                        )->a( n = `class`    v = `sapUiTinyMargin`
                        )->a( n = `wrapping` v = `true`
                        )->a( n = `text`     v = `1. The value displayed in the Badge is controlled by the Button - if the value is below 1, the badge is hidden; if value is above the 9999, it is displayed as 999+`
                    )->tag( `Text`
                        )->a( n = `class`    v = `sapUiTinyMargin`
                        )->a( n = `wrapping` v = `true`
                        )->a( n = `text`     v = `2. If an application developer wants to control more precisely the value and appearance of the Badge, ` &&
                                                 `that can be done as it is presented in this sample, but the constraints mentioned in (1) cannot be exceeded!` ).

    client->view_display( view->stringify( ) ).

    " A rebuilt view holds NEW Buttons, and the accepted badge bounds do not
    " travel with it: badgeMinValue/badgeMaxValue are no properties at all
    " (badgeStyle is the only badge property Button declares), they live in
    " the private _badgeMinValue/_badgeMaxValue that Button.init resets to
    " 1/9999. badgemin/badgemax and min_accepted/max_accepted survive as
    " class state, so re-issue the two setters here - min first, so the max
    " setter's lower guard already sees the restored minimum. A value equal
    " to the Button's own default needs no call: the setter rejects an
    " unchanged value and logs it as invalid
    IF min_accepted > 1.
      badge_min_apply( ).
    ENDIF.
    IF max_accepted < 9999.
      badge_max_apply( ).
    ENDIF.

  ENDMETHOD.


  METHOD badge_min_apply.

    " BUTTON_IDS.forEach: only the two Default buttons, never the Attention ones
    DATA temp1 TYPE string_table.
    DATA temp2 LIKE LINE OF temp1.
    DATA temp3 TYPE string_table.
    DATA temp4 LIKE LINE OF temp3.
    CLEAR temp1.
    INSERT `DefaultIconButton` INTO TABLE temp1.
    INSERT `setBadgeMinValue` INTO TABLE temp1.
    temp2 = |{ min_accepted }|.
    INSERT temp2 INTO TABLE temp1.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp1 ).
    CLEAR temp3.
    INSERT `DefaultTextButton` INTO TABLE temp3.
    INSERT `setBadgeMinValue` INTO TABLE temp3.
    temp4 = |{ min_accepted }|.
    INSERT temp4 INTO TABLE temp3.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp3 ).

  ENDMETHOD.


  METHOD badge_max_apply.

    DATA temp5 TYPE string_table.
    DATA temp6 LIKE LINE OF temp5.
    DATA temp7 TYPE string_table.
    DATA temp8 LIKE LINE OF temp7.
    CLEAR temp5.
    INSERT `DefaultIconButton` INTO TABLE temp5.
    INSERT `setBadgeMaxValue` INTO TABLE temp5.
    temp6 = |{ max_accepted }|.
    INSERT temp6 INTO TABLE temp5.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp5 ).
    CLEAR temp7.
    INSERT `DefaultTextButton` INTO TABLE temp7.
    INSERT `setBadgeMaxValue` INTO TABLE temp7.
    temp8 = |{ max_accepted }|.
    INSERT temp8 INTO TABLE temp7.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp7 ).

  ENDMETHOD.


  METHOD on_event.

    CASE client->get_event( ).

      WHEN `MIN_CHANGE`.
        " minChangeHandler: accept 1 <= min <= current max, else reset the
        " field to the last accepted value (business logic server-side)
        IF badgemin >= 1 AND badgemin <= max_accepted.
          min_accepted = badgemin.
          badge_min_apply( ).
        ELSE.
          badgemin = min_accepted.
        ENDIF.

      WHEN `MAX_CHANGE`.
        " maxChangeHandler: accept min <= max <= 9999, else reset
        IF badgemax <= 9999 AND badgemax >= min_accepted.
          max_accepted = badgemax.
          badge_max_apply( ).
        ELSE.
          badgemax = max_accepted.
        ENDIF.

    ENDCASE.

  ENDMETHOD.


  METHOD model_init.

    " onInit's model seed 1:1
    badgemin     = 1.
    badgemax     = 9999.
    badgecurrent = 1.
    buttontype   = `Default`.
    min_accepted = 1.
    max_accepted = 9999.

  ENDMETHOD.

ENDCLASS.
